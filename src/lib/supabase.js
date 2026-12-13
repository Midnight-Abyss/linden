import { createClient } from '@supabase/supabase-js';
import { validateSupabaseBrowserConfig } from './supabaseConfig.mjs';

const config = validateSupabaseBrowserConfig(
  import.meta.env?.VITE_SUPABASE_URL,
  import.meta.env?.VITE_SUPABASE_ANON_KEY
);

export const supabase = createClient(config.url, config.anonKey, {
  auth: {
    autoRefreshToken: true,
    persistSession: true,
  }
});
