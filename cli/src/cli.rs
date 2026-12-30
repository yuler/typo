use clap::{Args, Parser, Subcommand, ValueEnum};

#[derive(Debug, Parser)]
#[command(
    name = "typo",
    version = env!("TYPO_APP_VERSION"),
    about = "AI-powered text refinement CLI engine for typo",
    propagate_version = true
)]
pub struct Cli {
    /// Output machine-readable JSON (or NDJSON event stream for long-running commands)
    #[arg(long, global = true)]
    pub json: bool,

    #[command(subcommand)]
    pub command: Commands,
}

#[derive(Debug, Subcommand)]
pub enum Commands {
    /// Refine text from argument, stdin, or current OS selection
    Refine(RefineArgs),

    /// Capture the selection, choose a prompt in a dmenu-style picker, then refine and paste
    Pick(PickArgs),

    /// Check that this desktop has what typo needs (clipboard, key injection, picker, sign-in)
    Doctor,

    /// Capture the current selection and focused window metadata (for GUI quick pickers)
    Capture(CaptureArgs),

    /// Paste text into the focused window (no AI). Used by desktop GUIs after a preview.
    Paste(PasteArgs),

    /// Manage authentication with typo server (device flow)
    Auth {
        #[command(subcommand)]
        command: AuthCommands,
    },

    /// Read or update local typo configuration (~/.config/typo/settings.json)
    Config {
        #[command(subcommand)]
        command: ConfigCommands,
    },

    /// Manage slash prompts and default prompt (with optional server sync)
    #[command(alias = "prompts")]
    Prompt {
        #[command(subcommand)]
        command: PromptsCommands,
    },

    /// View or delete server-side completion history
    History {
        #[command(subcommand)]
        command: HistoryCommands,
    },

    /// Review flashcards distilled nightly from your completion history
    #[command(alias = "flashcards")]
    Flashcard {
        #[command(subcommand)]
        command: FlashcardsCommands,
    },

    /// Inspect local Ollama server availability and models
    Ollama {
        #[command(subcommand)]
        command: OllamaCommands,
    },

    /// Check for updates, view merged changelogs, or self-update the typo CLI
    #[command(visible_alias = "upgrade")]
    Update(UpdateArgs),

    /// Generate or install shell auto-completion scripts
    #[command(alias = "completions")]
    Completion {
        #[command(subcommand)]
        command: CompletionCommands,
    },
}

#[derive(Debug, Args)]
pub struct RefineArgs {
    /// Text to refine (if omitted and --selection is not set, reads from stdin)
    pub text: Option<String>,

    /// Explicit text input (alternative to positional argument)
    #[arg(long)]
    pub input: Option<String>,

    /// Capture currently selected text from the focused window
    #[arg(long, short = 's')]
    pub selection: bool,

    /// If selection is empty, trigger Ctrl/Cmd+A and retry selection capture
    #[arg(long)]
    pub autoselect: bool,

    /// Paste the refined result back into the focused window
    #[arg(long, short = 'p')]
    pub paste: bool,

    /// Copy the refined result to the clipboard
    #[arg(long, short = 'c')]
    pub copy: bool,

    /// Explicit slash prompt key (e.g. /fix) or raw system prompt text
    #[arg(long)]
    pub prompt: Option<String>,

    /// Override configured AI provider (typo | deepseek | bailian | ollama | custom)
    #[arg(long)]
    pub provider: Option<String>,

    /// Disable status reporting (Omarchy bar / desktop notifications)
    #[arg(long)]
    pub no_notify: bool,
}

#[derive(Debug, Args)]
pub struct CaptureArgs {
    /// If selection is empty, trigger Ctrl/Cmd+A and retry selection capture
    #[arg(long)]
    pub autoselect: bool,
}

#[derive(Debug, Args)]
pub struct PasteArgs {
    /// Text to paste (if omitted, reads from stdin unless --input is set)
    pub text: Option<String>,

    /// Explicit text input (alternative to positional argument)
    #[arg(long)]
    pub input: Option<String>,

    /// Also leave the text on the clipboard after pasting
    #[arg(long, short = 'c')]
    pub copy: bool,

    /// Refocus this window id (from `typo capture --json`) before pasting
    #[arg(long)]
    pub window: Option<String>,
}

#[derive(Debug, Args)]
pub struct PickArgs {
    /// If selection is empty, trigger Ctrl/Cmd+A and retry selection capture
    #[arg(long)]
    pub autoselect: bool,

    /// Override configured AI provider (typo | deepseek | bailian | ollama | custom)
    #[arg(long)]
    pub provider: Option<String>,

    /// Override the configured picker command (dmenu protocol; `{prompt}` is the context label)
    #[arg(long)]
    pub picker: Option<String>,

    /// Disable status reporting (Omarchy bar / desktop notifications)
    #[arg(long)]
    pub no_notify: bool,
}

#[derive(Debug, Subcommand)]
pub enum AuthCommands {
    /// Sign in using device authorization flow
    Login {
        /// Do not automatically open the verification URL in a browser
        #[arg(long)]
        no_open: bool,
    },

    /// Show current authentication status (and optionally verify session with server)
    Status {
        /// Verify token against GET /api/v1/session
        #[arg(long)]
        verify: bool,
    },

    /// Sign out and clear local auth credentials
    Logout,
}

#[derive(Debug, Subcommand)]
pub enum ConfigCommands {
    /// Print all configuration settings
    List,

    /// Print the path to the active configuration directory
    Path,

    /// Get a single configuration value by key
    Get {
        /// Setting key (e.g. ai_provider, default_prompt, autoselect, copy_result, deepseek_api_key, ollama_model, locale, picker, status)
        key: String,
    },

    /// Set a configuration value by key
    Set {
        /// Setting key
        key: String,

        /// Setting value
        value: String,
    },
}

#[derive(Debug, Subcommand)]
pub enum PromptsCommands {
    /// List configured slash prompts
    List {
        /// Output one prompt per line as "<key>\t<aliases>\t<value>" for dmenu/walker integration
        #[arg(long)]
        plain: bool,
    },

    /// Add a new slash prompt (and sync to server when signed in)
    Add {
        /// Command key starting with / (e.g. /fix)
        #[arg(long)]
        key: String,

        /// System prompt instruction
        #[arg(long)]
        value: String,

        /// Optional aliases starting with / (repeatable)
        #[arg(long = "alias")]
        aliases: Vec<String>,
    },

    /// Update an existing slash prompt by id or key
    Update {
        /// Existing prompt id or key (e.g. /fix)
        target: String,

        /// New key
        #[arg(long)]
        key: Option<String>,

        /// New value
        #[arg(long)]
        value: Option<String>,

        /// Replace aliases (repeatable)
        #[arg(long = "alias")]
        aliases: Option<Vec<String>>,
    },

    /// Delete a slash prompt by id or key
    Delete {
        /// Existing prompt id or key (e.g. /fix)
        target: String,
    },

    /// Sync slash prompts and default prompt from server
    Sync,

    /// Get or set the default prompt
    Default {
        /// New default prompt value (omit to print current default prompt)
        value: Option<String>,
    },
}

#[derive(Debug, Subcommand)]
pub enum HistoryCommands {
    /// List server-side completion history
    List {
        /// Page number (1-based)
        #[arg(long)]
        page: Option<u32>,
    },

    /// Delete a completion record by ID
    Delete {
        /// Completion ID
        id: String,
    },
}

#[derive(Debug, Subcommand)]
pub enum FlashcardsCommands {
    /// Show today's review deck
    Daily {
        /// Only cards for this language (ISO code, e.g. en, ja)
        #[arg(long)]
        language: Option<String>,

        /// Number of cards (1-20, server default 5)
        #[arg(long)]
        limit: Option<u32>,
    },

    /// List flashcards
    List {
        #[arg(long, value_enum)]
        status: Option<FlashcardStatus>,

        #[arg(long, value_enum)]
        category: Option<FlashcardCategory>,

        /// Only cards for this language (ISO code, e.g. en, ja)
        #[arg(long)]
        language: Option<String>,

        /// Page number (1-based)
        #[arg(long)]
        page: Option<u32>,
    },

    /// Show one flashcard
    Show {
        /// Flashcard ID
        id: String,
    },

    /// Record a review decision for a flashcard
    Review {
        /// Flashcard ID
        id: String,

        #[arg(value_enum)]
        decision: FlashcardDecision,
    },

    /// Delete a flashcard
    Delete {
        /// Flashcard ID
        id: String,
    },
}

#[derive(Debug, Clone, Copy, ValueEnum)]
pub enum FlashcardStatus {
    Active,
    Mastered,
    Dismissed,
}

#[derive(Debug, Clone, Copy, ValueEnum)]
pub enum FlashcardCategory {
    Grammar,
    Expression,
    Spelling,
    Vocabulary,
}

#[derive(Debug, Clone, Copy, ValueEnum)]
pub enum FlashcardDecision {
    Master,
    Again,
    Dismiss,
}

#[derive(Debug, Subcommand)]
pub enum OllamaCommands {
    /// Check whether the local Ollama server is reachable
    Status,

    /// List available local Ollama models
    Models,
}

#[derive(Debug, Args)]
pub struct UpdateArgs {
    /// Only check for updates and show merged changelogs (do not install)
    #[arg(long)]
    pub check: bool,

    /// Starting version for changelog range (defaults to current CLI version)
    #[arg(long)]
    pub from: Option<String>,

    /// Target version for changelog range or self-update (defaults to latest release)
    #[arg(long)]
    pub to: Option<String>,
}

#[derive(Debug, Subcommand)]
pub enum CompletionCommands {
    /// Print shell completion script to stdout
    Generate {
        /// Target shell
        #[arg(value_enum)]
        shell: CompletionShell,
    },

    /// Install shell completion into your shell configuration file
    Install {
        /// Target shell (auto-detected from $SHELL when omitted)
        #[arg(value_enum)]
        shell: Option<CompletionShell>,
    },

    /// Remove shell completion from your shell configuration file
    Uninstall {
        /// Target shell (auto-detected from $SHELL when omitted)
        #[arg(value_enum)]
        shell: Option<CompletionShell>,
    },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, ValueEnum)]
pub enum CompletionShell {
    Bash,
    Zsh,
    Fish,
    Powershell,
}

impl CompletionShell {
    pub fn as_str(self) -> &'static str {
        match self {
            CompletionShell::Bash => "bash",
            CompletionShell::Zsh => "zsh",
            CompletionShell::Fish => "fish",
            CompletionShell::Powershell => "powershell",
        }
    }

    pub fn to_clap_shell(self) -> clap_complete::Shell {
        match self {
            CompletionShell::Bash => clap_complete::Shell::Bash,
            CompletionShell::Zsh => clap_complete::Shell::Zsh,
            CompletionShell::Fish => clap_complete::Shell::Fish,
            CompletionShell::Powershell => clap_complete::Shell::PowerShell,
        }
    }
}
