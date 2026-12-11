use std::cmp::Ordering;
use std::fmt;
use std::fs;
use std::path::PathBuf;

use reqwest::{Client, StatusCode};
use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::cli::UpdateArgs;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::update_install;

pub const DEFAULT_REPO: &str = "yuler/typo";
const DEFAULT_GITHUB_API: &str = "https://api.github.com";
const PER_PAGE: usize = 30;
const MAX_PAGES: usize = 2;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SemVer {
    pub major: u64,
    pub minor: u64,
    pub patch: u64,
}

impl SemVer {
    pub fn parse(raw: &str) -> Option<Self> {
        let trimmed = raw.trim().trim_start_matches('v').trim_start_matches('V');
        let core = trimmed
            .split(['-', '+'])
            .next()
            .filter(|s| !s.is_empty())?;
        let mut parts = core.split('.');
        let major = parts.next()?.parse::<u64>().ok()?;
        let minor = parts.next().unwrap_or("0").parse::<u64>().ok()?;
        let patch = parts.next().unwrap_or("0").parse::<u64>().ok()?;
        if parts.next().is_some() {
            return None;
        }
        Some(Self {
            major,
            minor,
            patch,
        })
    }

    pub fn is_dev(self) -> bool {
        self.major == 0 && self.minor == 0 && self.patch == 0
    }
}

impl Ord for SemVer {
    fn cmp(&self, other: &Self) -> Ordering {
        (self.major, self.minor, self.patch).cmp(&(other.major, other.minor, other.patch))
    }
}

impl PartialOrd for SemVer {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

impl fmt::Display for SemVer {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}.{}.{}", self.major, self.minor, self.patch)
    }
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct GithubRelease {
    pub tag_name: String,
    #[serde(default)]
    pub name: Option<String>,
    #[serde(default)]
    pub body: Option<String>,
    #[serde(default)]
    pub published_at: Option<String>,
    #[serde(default)]
    pub html_url: String,
    #[serde(default)]
    pub draft: bool,
    #[serde(default)]
    pub prerelease: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
struct ReleasesCache {
    etag: Option<String>,
    releases: Vec<GithubRelease>,
}

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct ReleaseNotesEntry {
    pub version: String,
    pub tag: String,
    pub published_at: Option<String>,
    pub url: String,
    pub changes: Vec<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct UpdateCheckResult {
    pub current_version: String,
    pub latest_version: Option<String>,
    pub target_version: Option<String>,
    pub update_available: bool,
    pub truncated: bool,
    pub compare_url: Option<String>,
    pub releases: Vec<ReleaseNotesEntry>,
}

pub fn repo_slug() -> String {
    std::env::var("TYPO_UPDATE_REPO")
        .ok()
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| DEFAULT_REPO.to_string())
}

fn github_api_base() -> String {
    std::env::var("TYPO_GITHUB_API_URL")
        .ok()
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| DEFAULT_GITHUB_API.to_string())
        .trim_end_matches('/')
        .to_string()
}

pub async fn run(api: &ApiClient, args: UpdateArgs, json: bool) -> Result<()> {
    if args.check {
        let result = check(api.http(), args.from.as_deref(), args.to.as_deref()).await?;
        if json {
            emit_json(&result);
        } else {
            print_check_human(&result);
        }
        return Ok(());
    }

    update_install::install(api.http(), args.to.as_deref(), json).await
}

pub async fn check(
    http: &Client,
    from_arg: Option<&str>,
    to_arg: Option<&str>,
) -> Result<UpdateCheckResult> {
    let raw_from = from_arg.unwrap_or(env!("TYPO_APP_VERSION"));
    let from_ver = SemVer::parse(raw_from).ok_or_else(|| {
        TypoError::InvalidInput(format!("Invalid --from version: {raw_from}"))
    })?;

    let to_ver = match to_arg {
        Some(raw) => Some(SemVer::parse(raw).ok_or_else(|| {
            TypoError::InvalidInput(format!("Invalid --to version: {raw}"))
        })?),
        None => None,
    };

    let repo = repo_slug();
    let (raw_releases, fetched_full_last_page) = fetch_releases(http, &repo, from_ver).await?;
    Ok(build_check_result(
        &repo,
        from_ver,
        to_ver,
        &raw_releases,
        fetched_full_last_page,
    ))
}

fn cache_path() -> PathBuf {
    let base = dirs::cache_dir().unwrap_or_else(std::env::temp_dir);
    base.join("typo").join("releases-cache.json")
}

fn load_cache() -> Option<ReleasesCache> {
    let data = fs::read_to_string(cache_path()).ok()?;
    serde_json::from_str(&data).ok()
}

fn save_cache(cache: &ReleasesCache) {
    let path = cache_path();
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(json) = serde_json::to_string(cache) {
        let _ = fs::write(path, json);
    }
}

fn github_token() -> Option<String> {
    std::env::var("GITHUB_TOKEN")
        .ok()
        .or_else(|| std::env::var("GH_TOKEN").ok())
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

async fn fetch_page(
    http: &Client,
    repo: &str,
    page: usize,
    etag: Option<&str>,
) -> Result<(Option<Vec<GithubRelease>>, Option<String>)> {
    let url = format!(
        "{}/repos/{}/releases?per_page={}&page={}",
        github_api_base(),
        repo,
        PER_PAGE,
        page
    );

    let mut req = http
        .get(&url)
        .header("Accept", "application/vnd.github+json")
        .header("X-GitHub-Api-Version", "2022-11-28")
        .header(
            "User-Agent",
            format!("Typo-CLI/{}", env!("TYPO_APP_VERSION")),
        );

    if let Some(tag) = etag {
        req = req.header("If-None-Match", tag);
    }
    if let Some(token) = github_token() {
        req = req.header("Authorization", format!("Bearer {token}"));
    }

    let response = req.send().await?;
    let status = response.status();

    if status == StatusCode::NOT_MODIFIED {
        return Ok((None, etag.map(str::to_string)));
    }

    if status == StatusCode::FORBIDDEN || status == StatusCode::TOO_MANY_REQUESTS {
        let msg = response.text().await.unwrap_or_default();
        return Err(TypoError::RateLimited(if msg.trim().is_empty() {
            "GitHub API rate limit exceeded".to_string()
        } else {
            msg
        }));
    }

    if !status.is_success() {
        let msg = response.text().await.unwrap_or_default();
        return Err(TypoError::Api {
            status: status.as_u16(),
            message: if msg.trim().is_empty() {
                format!("GitHub Releases request failed (HTTP {})", status.as_u16())
            } else {
                msg
            },
        });
    }

    let new_etag = response
        .headers()
        .get("etag")
        .and_then(|v| v.to_str().ok())
        .map(str::to_string);
    let releases = response.json::<Vec<GithubRelease>>().await?;
    Ok((Some(releases), new_etag))
}

async fn fetch_releases(
    http: &Client,
    repo: &str,
    from_ver: SemVer,
) -> Result<(Vec<GithubRelease>, bool)> {
    let cached = load_cache();
    let cached_etag = cached.as_ref().and_then(|c| c.etag.as_deref());

    let mut page1 = match fetch_page(http, repo, 1, cached_etag).await {
        Ok((Some(releases), new_etag)) => {
            save_cache(&ReleasesCache {
                etag: new_etag,
                releases: releases.clone(),
            });
            releases
        }
        Ok((None, _)) => cached.map(|c| c.releases).unwrap_or_default(),
        Err(TypoError::RateLimited(msg)) => {
            if let Some(c) = cached {
                c.releases
            } else {
                return Err(TypoError::RateLimited(msg));
            }
        }
        Err(err) => return Err(err),
    };

    let mut fetched_full_last_page = page1.len() >= PER_PAGE;

    // Fetch a second page if the user's starting version is older than the oldest release on page 1.
    if fetched_full_last_page && !from_ver.is_dev() && MAX_PAGES >= 2 {
        let oldest_on_page1 = page1
            .iter()
            .filter(|r| !r.draft && !r.prerelease)
            .filter_map(|r| SemVer::parse(&r.tag_name))
            .min();

        if oldest_on_page1.is_some_and(|oldest| oldest > from_ver) {
            if let Ok((Some(page2), _)) = fetch_page(http, repo, 2, None).await {
                fetched_full_last_page = page2.len() >= PER_PAGE;
                page1.extend(page2);
            }
        }
    }

    Ok((page1, fetched_full_last_page))
}

pub fn build_check_result(
    repo: &str,
    from_ver: SemVer,
    to_ver: Option<SemVer>,
    raw_releases: &[GithubRelease],
    fetched_full_last_page: bool,
) -> UpdateCheckResult {
    let mut stable: Vec<(SemVer, &GithubRelease)> = raw_releases
        .iter()
        .filter(|r| !r.draft && !r.prerelease)
        .filter_map(|r| SemVer::parse(&r.tag_name).map(|v| (v, r)))
        .collect();

    // Sort newest -> oldest, deduplicating by version if pages overlapped.
    stable.sort_by(|a, b| b.0.cmp(&a.0));
    stable.dedup_by(|a, b| a.0 == b.0);

    let latest = stable.first().map(|(v, _)| *v);
    let target = to_ver.or(latest);
    let update_available = target.is_some_and(|t| t > from_ver);

    let oldest_fetched = stable.last().map(|(v, _)| *v);
    let truncated = fetched_full_last_page
        && !from_ver.is_dev()
        && oldest_fetched.is_some_and(|oldest| oldest > from_ver);

    let releases: Vec<ReleaseNotesEntry> = match target {
        Some(target_v) if target_v > from_ver => stable
            .into_iter()
            .filter(|(v, _)| *v > from_ver && *v <= target_v)
            .map(|(v, r)| ReleaseNotesEntry {
                version: v.to_string(),
                tag: r.tag_name.clone(),
                published_at: r.published_at.clone(),
                url: if r.html_url.is_empty() {
                    format!("https://github.com/{repo}/releases/tag/{}", r.tag_name)
                } else {
                    r.html_url.clone()
                },
                changes: parse_release_changes(r.body.as_deref().unwrap_or("")),
            })
            .collect(),
        _ => Vec::new(),
    };

    let compare_url = match target {
        Some(target_v) if !from_ver.is_dev() && target_v > from_ver => Some(format!(
            "https://github.com/{repo}/compare/v{from_ver}...v{target_v}"
        )),
        _ => None,
    };

    UpdateCheckResult {
        current_version: from_ver.to_string(),
        latest_version: latest.map(|v| v.to_string()),
        target_version: target.map(|v| v.to_string()),
        update_available,
        truncated,
        compare_url,
        releases,
    }
}

/// Extract clean change items from a GitHub Release markdown body.
/// Strips boilerplate headings (`## What's Changed`), `Updated Scopes:`,
/// `**Full Changelog**: ...`, HTML comments, and trailing `by @author in <PR URL>`.
pub fn parse_release_changes(body: &str) -> Vec<String> {
    let mut changes = Vec::new();
    let mut in_comment = false;

    for raw_line in body.lines() {
        let line = raw_line.trim();
        if line.is_empty() {
            continue;
        }

        if line.starts_with("<!--") {
            if !line.ends_with("-->") {
                in_comment = true;
            }
            continue;
        }
        if in_comment {
            if line.ends_with("-->") {
                in_comment = false;
            }
            continue;
        }

        // Skip markdown headings and GitHub auto-generated boilerplate.
        if line.starts_with('#')
            || line.starts_with("Updated Scopes:")
            || line.starts_with("**Full Changelog**")
            || line.starts_with("Full Changelog:")
            || line.starts_with("---")
        {
            continue;
        }

        let item = line
            .strip_prefix("* ")
            .or_else(|| line.strip_prefix("- "))
            .or_else(|| line.strip_prefix("• "))
            .unwrap_or(line)
            .trim();

        let cleaned = strip_pr_attribution(item);
        if !cleaned.is_empty() {
            changes.push(cleaned);
        }
    }

    changes
}

fn strip_pr_attribution(item: &str) -> String {
    // Pattern from `gh release --generate-notes`:
    // "<title> by @user in https://github.com/owner/repo/pull/123"
    if let Some(by_idx) = item.rfind(" by @") {
        let tail = &item[by_idx + 5..];
        if let Some(in_idx) = tail.find(" in http") {
            let url = tail[in_idx + 4..].trim();
            let prefix = item[..by_idx].trim_end();
            if let Some(pr_num) = extract_pr_number(url) {
                if prefix.contains(&format!("(#{pr_num})")) {
                    return prefix.to_string();
                }
                return format!("{prefix} (#{pr_num})");
            }
            return prefix.to_string();
        }
    }
    item.to_string()
}

fn extract_pr_number(url: &str) -> Option<&str> {
    let trimmed = url.trim_end_matches('/');
    let (_, num) = trimmed.rsplit_once("/pull/")?;
    if !num.is_empty() && num.chars().all(|c| c.is_ascii_digit()) {
        Some(num)
    } else {
        None
    }
}

fn print_check_human(result: &UpdateCheckResult) {
    if !result.update_available {
        println!("typo v{} is up to date.", result.current_version);
        return;
    }

    let target = result
        .target_version
        .as_deref()
        .or(result.latest_version.as_deref())
        .unwrap_or("latest");
    println!("Update available: v{} -> v{}", result.current_version, target);

    for rel in &result.releases {
        println!("\n{}", rel.tag);
        if rel.changes.is_empty() {
            println!("  (no release notes)");
        } else {
            for change in &rel.changes {
                println!("  - {change}");
            }
        }
    }

    if result.truncated {
        if let Some(url) = &result.compare_url {
            println!("\nMore changes: {url}");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_semver_variants() {
        assert_eq!(
            SemVer::parse("v2.0.7"),
            Some(SemVer {
                major: 2,
                minor: 0,
                patch: 7
            })
        );
        assert_eq!(
            SemVer::parse("1.2"),
            Some(SemVer {
                major: 1,
                minor: 2,
                patch: 0
            })
        );
        assert_eq!(SemVer::parse("2.0.7-rc.1"), SemVer::parse("2.0.7"));
        assert!(SemVer::parse("not-a-version").is_none());
        assert!(SemVer::parse("1.2.3.4").is_none());
    }

    #[test]
    fn cleans_github_release_notes() {
        let body = r#"Updated Scopes: desktop-macos

## What's Changed
* ✨ [omarchy]: Match bar glyph to macOS menu-bar T tile by @yuler in https://github.com/yuler/typo/pull/142
* 👷 [release]: Route release builds by changed scope by @yuler in https://github.com/yuler/typo/pull/144
* 🐛 [cli]: Already has (#145) by @yuler in https://github.com/yuler/typo/pull/145

**Full Changelog**: https://github.com/yuler/typo/compare/v2.0.6...v2.0.7
"#;
        let changes = parse_release_changes(body);
        assert_eq!(
            changes,
            vec![
                "✨ [omarchy]: Match bar glyph to macOS menu-bar T tile (#142)",
                "👷 [release]: Route release builds by changed scope (#144)",
                "🐛 [cli]: Already has (#145)",
            ]
        );
    }

    #[test]
    fn merges_range_newest_first_excluding_from_and_drafts() {
        let mk = |tag: &str, body: &str, draft: bool, pre: bool| GithubRelease {
            tag_name: tag.to_string(),
            name: Some(tag.to_string()),
            body: Some(body.to_string()),
            published_at: Some("2026-12-10T00:00:00Z".to_string()),
            html_url: format!("https://github.com/yuler/typo/releases/tag/{tag}"),
            draft,
            prerelease: pre,
        };

        let raw = vec![
            mk("v1.6.0", "* feat 1.6", false, false),
            mk("v1.5.0-beta.1", "* beta", false, true),
            mk("v1.5.0", "* feat 1.5", false, false),
            mk("v1.4.0", "* feat 1.4", true, false), // draft ignored
            mk("v1.2.0", "* feat 1.2", false, false),
            mk("v1.1.0", "* feat 1.1", false, false),
            mk("v1.0.0", "* feat 1.0", false, false),
        ];

        let res = build_check_result(
            "yuler/typo",
            SemVer::parse("1.0.0").unwrap(),
            SemVer::parse("1.5.0"),
            &raw,
            false,
        );

        assert!(res.update_available);
        assert_eq!(res.latest_version.as_deref(), Some("1.6.0"));
        assert_eq!(res.target_version.as_deref(), Some("1.5.0"));
        assert!(!res.truncated);
        assert_eq!(
            res.compare_url.as_deref(),
            Some("https://github.com/yuler/typo/compare/v1.0.0...v1.5.0")
        );

        let versions: Vec<&str> = res.releases.iter().map(|r| r.version.as_str()).collect();
        assert_eq!(versions, vec!["1.5.0", "1.2.0", "1.1.0"]);
    }
}
