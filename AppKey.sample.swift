// This file is gitignored and never committed — it contains the real
// YouVersion Platform app key and Supabase project credentials.
// See README.md for setup instructions.
enum ValleyAppKey {
    /// https://platform.youversion.com/
    static let key = "PASTE_YOUR_APP_KEY_HERE"

    /// Supabase dashboard → Project Settings → API. Ask Kynaston for the team project.
    static let supabaseURL = "https://YOUR_PROJECT_REF.supabase.co"
    /// The public anon key only. NEVER put the service-role key or any LLM key in the app.
    static let supabaseAnonKey = "PASTE_SUPABASE_ANON_KEY_HERE"
}
