mod ai;
mod api;
mod auth;
mod capture;
mod cli;
mod completion;
mod desktop;
mod doctor;
mod error;
mod flashcards;
mod history;
mod notify;
mod output;
mod paste;
mod pick;
mod prompts;
mod refine;
mod slash_prompts;
mod storage;
mod system;
mod update;
mod update_install;

use clap::Parser;

use crate::api::ApiClient;
use crate::cli::{
    AuthCommands, Cli, Commands, CompletionCommands, ConfigCommands, FlashcardsCommands,
    HistoryCommands, OllamaCommands, PromptsCommands,
};
use crate::error::Result;
use crate::output::{emit_error, emit_json, emit_local_banner};
use crate::storage::{
    config_list_value, is_secret_config_key, redact_secret_value, Storage,
};

#[tokio::main]
async fn main() {
    let cli = Cli::parse();
    let json = cli.json;

    let suppress_banner = matches!(
        cli.command,
        Commands::Completion {
            command: CompletionCommands::Generate { .. }
        }
    );
    if !suppress_banner {
        emit_local_banner(json);
    }

    if let Err(err) = run(cli).await {
        emit_error(&err, json);
        std::process::exit(err.exit_code());
    }
}

async fn run(cli: Cli) -> Result<()> {
    let json = cli.json;

    if let Commands::Completion { command } = cli.command {
        return match command {
            CompletionCommands::Generate { shell } => completion::generate(shell),
            CompletionCommands::Install { shell } => completion::install(shell, json),
            CompletionCommands::Uninstall { shell } => completion::uninstall(shell, json),
        };
    }

    let storage = Storage::open()?;
    let api = ApiClient::new()?;

    match cli.command {
        Commands::Refine(args) => refine::run(&storage, &api, args, json).await,
        Commands::Pick(args) => pick::run(&storage, &api, args, json).await,
        Commands::Doctor => doctor::run(&storage, json),
        Commands::Capture(args) => capture::run(&storage, args, json).await,
        Commands::Paste(args) => paste::run(args, json).await,

        Commands::Auth { command } => match command {
            AuthCommands::Login { no_open } => auth::login(&storage, &api, no_open, json).await,
            AuthCommands::Status { verify } => auth::status(&storage, &api, verify, json).await,
            AuthCommands::Logout => auth::logout(&storage, &api, json).await,
        },

        Commands::Config { command } => handle_config(&storage, &api, command, json).await,

        Commands::Prompt { command } => match command {
            PromptsCommands::List { plain } => prompts::list(&storage, plain, json),
            PromptsCommands::Add {
                key,
                value,
                aliases,
            } => prompts::add(&storage, &api, key, value, aliases, json).await,
            PromptsCommands::Update {
                target,
                key,
                value,
                aliases,
            } => prompts::update(&storage, &api, target, key, value, aliases, json).await,
            PromptsCommands::Delete { target } => prompts::delete(&storage, &api, target, json).await,
            PromptsCommands::Sync => prompts::sync(&storage, &api, json).await,
            PromptsCommands::Default { value } => {
                prompts::default_prompt(&storage, &api, value, json).await
            }
        },

        Commands::History { command } => match command {
            HistoryCommands::List { page } => history::list(&storage, &api, page, json).await,
            HistoryCommands::Delete { id } => history::delete(&storage, &api, &id, json).await,
        },

        Commands::Flashcard { command } => match command {
            FlashcardsCommands::Daily { language, limit } => {
                flashcards::daily(&storage, &api, language.as_deref(), limit, json).await
            }
            FlashcardsCommands::List { status, category, language, page } => {
                let filters = flashcards::ListFilters { status, category, language, page };
                flashcards::list(&storage, &api, filters, json).await
            }
            FlashcardsCommands::Show { id } => flashcards::show(&storage, &api, &id, json).await,
            FlashcardsCommands::Review { id, decision } => {
                flashcards::review(&storage, &api, &id, decision, json).await
            }
            FlashcardsCommands::Delete { id } => flashcards::delete(&storage, &api, &id, json).await,
        },

        Commands::Ollama { command } => match command {
            OllamaCommands::Status => ai::ollama_status(&api, json).await,
            OllamaCommands::Models => ai::ollama_models(&api, json).await,
        },

        Commands::Update(args) => update::run(&api, args, json).await,

        Commands::Completion { .. } => unreachable!("handled before storage/api init"),
    }
}

async fn handle_config(
    storage: &Storage,
    api: &ApiClient,
    command: ConfigCommands,
    json: bool,
) -> Result<()> {
    match command {
        ConfigCommands::List => {
            let settings = storage.load_settings()?;
            let auth = storage.load_auth()?;
            let value = config_list_value(&settings, &auth)?;
            if json {
                emit_json(&value);
            } else {
                println!("{}", serde_json::to_string_pretty(&value)?);
            }
        }
        ConfigCommands::Path => {
            let dir = storage.dir().to_string_lossy().to_string();
            if json {
                emit_json(&serde_json::json!({
                    "dir": dir,
                    "settings": storage.settings_path().to_string_lossy(),
                    "auth": storage.auth_path().to_string_lossy(),
                }));
            } else {
                println!("{dir}");
            }
        }
        ConfigCommands::Get { key } => {
            let value = if is_secret_config_key(&key) {
                let secret = storage.get_secret_key(&key)?;
                serde_json::Value::String(redact_secret_value(&secret))
            } else {
                let settings = storage.load_settings()?;
                settings.get_key(&key)?
            };
            if json {
                emit_json(&serde_json::json!({ "key": key, "value": value }));
            } else if let Some(s) = value.as_str() {
                println!("{s}");
            } else {
                println!("{value}");
            }
        }
        ConfigCommands::Set { key, value } => {
            if is_secret_config_key(&key) {
                storage.set_secret_key(&key, &value)?;
                let displayed = redact_secret_value(&value);
                if json {
                    emit_json(&serde_json::json!({ "key": key, "value": displayed }));
                } else {
                    println!("{key} = {displayed}");
                }
                return Ok(());
            }

            let mut settings = storage.load_settings()?;
            let updated = settings.set_key(&key, &value)?;

            if key == "slash_prompts" {
                prompts::persist_slash_prompts(storage, api, &mut settings).await?;
            } else {
                storage.save_settings(&settings)?;
                if key == "default_prompt" {
                    prompts::sync_default_prompt_if_logged_in(storage, api, &settings.default_prompt)
                        .await?;
                }
            }

            if json {
                emit_json(&serde_json::json!({ "key": key, "value": updated }));
            } else {
                println!("{key} = {updated}");
            }
        }
    }
    Ok(())
}
