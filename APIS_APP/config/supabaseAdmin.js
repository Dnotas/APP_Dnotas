// Cliente Supabase com a service_role key — bypassa RLS, só pode ser usado
// server-side (nunca no frontend). Usado só pelas rotas /api/admin/* pra
// criar/alterar usuários reais no Supabase Auth.
const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabaseUrl = process.env.SUPABASE_URL;
const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !serviceRoleKey) {
    console.error('❌ ERRO: SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY são obrigatórias para o cliente admin do Supabase');
    console.log('ℹ️ As rotas /api/admin/* vão falhar até essas variáveis serem configuradas no .env');
}

const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
        autoRefreshToken: false,
        persistSession: false,
        detectSessionInUrl: false
    }
});

module.exports = { supabaseAdmin };
