import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const SUPABASE_URL = 'https://cqqeylhspmpilzgmqfiu.supabase.co';
const SUPABASE_ANON_KEY =
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNxcWV5bGhzcG1waWx6Z21xZml1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTk1MTgxNTcsImV4cCI6MjA3NTA5NDE1N30.sPk51xxT7KBFp0_KC674PS62nwXNtBpo7UCKRm6ZEeY';

// Singleton de módulo: AppLayout é desmontado/remontado a cada troca de rota
// (cada tela se envolve no próprio <AppLayout>), então sem cache aqui cada
// navegação criava um SupabaseClient (e canal WebSocket) novo — gerando avisos
// de "Multiple GoTrueClient instances", conexões desperdiçadas e uma janela
// sem notificação durante a troca.
let clienteSingleton: SupabaseClient | null = null;

export function criarClienteRealtime(): SupabaseClient {
  if (!clienteSingleton) {
    clienteSingleton = createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
  }
  return clienteSingleton;
}
