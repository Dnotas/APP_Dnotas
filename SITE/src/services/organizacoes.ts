import { createClient } from '@supabase/supabase-js'

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || 'https://cqqeylhspmpilzgmqfiu.supabase.co'
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY || 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNxcWV5bGhzcG1waWx6Z21xZml1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTk1MTgxNTcsImV4cCI6MjA3NTA5NDE1N30.sPk51xxT7KBFp0_KC674PS62nwXNtBpo7UCKRm6ZEeY'

// Exportado porque o authStore precisa chamar setSession/onAuthStateChange
// neste MESMO client — é ele quem faz signInWithPassword() no login() abaixo,
// então é o único que recebe o TOKEN_REFRESHED automático do autoRefreshToken
// (ligado por padrão aqui). Sem isso, o access_token (dura só 1h) nunca era
// renovado e toda ação admin (contagem de chamados, criar funcionário, etc.)
// passava a voltar 401 depois de 1h logado.
export const supabase = createClient(supabaseUrl, supabaseKey)

export interface Organizacao {
  id: string
  nome: string
  tipo: 'matriz' | 'filial'
  codigo?: string
  cnpj?: string
  endereco?: string
  telefone?: string
  email?: string
  responsavel?: string
  matriz_id?: string
  ativo: boolean
  created_at: string
  updated_at?: string
}

export interface Funcionario {
  id: string
  nome: string
  email: string
  cargo: string
  organizacao_id: string
  organizacao_nome?: string
  role: 'super_admin' | 'admin' | 'manager' | 'operator'
  ativo: boolean
  atendimento_ativo?: boolean
  ultimo_login?: string
  created_at: string
}

export interface FuncionarioCreate {
  nome: string
  email: string
  senha: string
  cargo: string
  organizacao_id: string
  role: 'super_admin' | 'admin' | 'manager' | 'operator'
}

export interface OrganizacaoCreate {
  id: string
  nome: string
  tipo: 'matriz' | 'filial'
  codigo?: string
  cnpj?: string
  endereco?: string
  telefone?: string
  email?: string
  responsavel?: string
  matriz_id?: string
}

class OrganizacoesService {
  // Login usando Supabase Auth
  async login(email: string, senha: string) {
    try {
      console.log('OrganizacoesService: Tentando login com Supabase Auth:', email)
      
      // Fazer login com Supabase Auth
      const { data: authData, error: authError } = await supabase.auth.signInWithPassword({
        email: email,
        password: senha
      })

      console.log('OrganizacoesService: Resposta Supabase Auth:', {
        temSessao: !!authData.session,
        userId: authData.user?.id,
        authError
      })

      if (authError || !authData.user) {
        return { success: false, error: 'Credenciais inválidas' }
      }

      // Buscar dados do funcionário usando o auth_user_id
      const { data: funcionarioData, error: funcionarioError } = await supabase
        .from('funcionarios')
        .select(`
          id, nome, email, cargo, role, ativo, atendimento_ativo, ultimo_login,
          organizacao_id
        `)
        .eq('auth_user_id', authData.user.id)
        .eq('ativo', true)
        .single()

      console.log('OrganizacoesService: Dados funcionário:', { funcionarioData, funcionarioError })

      if (funcionarioError || !funcionarioData) {
        return { success: false, error: 'Funcionário não encontrado' }
      }

      // Buscar informações da organização
      let organizacao_nome = 'Organização'
      let organizacao_tipo = 'matriz'
      
      if (funcionarioData.organizacao_id) {
        const { data: orgData } = await supabase
          .from('organizacoes')
          .select('nome, tipo')
          .eq('id', funcionarioData.organizacao_id)
          .single()
        
        if (orgData) {
          organizacao_nome = orgData.nome
          organizacao_tipo = orgData.tipo
        }
      }

      // Atualizar último login — via backend (service_role): UPDATE direto
      // em funcionarios com a anon key sempre volta 403 desde que a escrita
      // nessa tabela foi travada pra só o backend (achado testando login ao
      // vivo com uma conta nova). Dispara sem bloquear o login em si: se
      // falhar, perde-se só o timestamp de último login, não o acesso.
      if (authData.session?.access_token) {
        fetch(`${import.meta.env.VITE_API_URL}/api/admin/funcionarios/marcar-login`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${authData.session.access_token}` }
        }).catch((err) => console.error('Erro ao marcar último login:', err))
      }

      return {
        success: true,
        token: authData.session?.access_token,
        refreshToken: authData.session?.refresh_token,
        funcionario: {
          ...funcionarioData,
          auth_user_id: authData.user.id,
          organizacao_nome,
          organizacao_tipo
        }
      }
    } catch (error) {
      console.error('Erro no login:', error)
      return { success: false, error: 'Erro interno do servidor' }
    }
  }

  // Logout do Supabase Auth
  async logout() {
    try {
      await supabase.auth.signOut()
      return { success: true }
    } catch (error) {
      console.error('Erro no logout:', error)
      return { success: false }
    }
  }

  // Listar todas as organizações (só matriz pode ver)
  async getOrganizacoes() {
    try {
      console.log('OrganizacoesService: Buscando organizações...')
      
      const { data, error } = await supabase
        .from('organizacoes')
        .select('*')
        .eq('ativo', true)
        .order('tipo, nome')

      console.log('OrganizacoesService: Resposta organizações:', { data, error })

      if (error) throw error

      return { success: true, organizacoes: data }
    } catch (error) {
      console.error('Erro ao buscar organizações:', error)
      return { success: false, error: 'Erro ao buscar organizações' }
    }
  }

  // Listar filiais (para matriz)
  async getFiliais() {
    try {
      console.log('OrganizacoesService: Buscando filiais...')
      
      const { data, error } = await supabase
        .from('organizacoes')
        .select('*')
        .eq('tipo', 'filial')
        .eq('ativo', true)
        .order('nome')

      console.log('OrganizacoesService: Resposta filiais:', { data, error })

      if (error) throw error

      return { success: true, filiais: data }
    } catch (error) {
      console.error('Erro ao buscar filiais:', error)
      return { success: false, error: 'Erro ao buscar filiais' }
    }
  }

  // Criar nova filial (só matriz)
  async criarFilial(filial: OrganizacaoCreate) {
    try {
      console.log('OrganizacoesService: Criando filial:', filial)
      
      const { data, error } = await supabase
        .from('organizacoes')
        .insert([{
          ...filial,
          tipo: 'filial',
          matriz_id: 'matriz',
          ativo: true
        }])
        .select()
        .single()

      console.log('OrganizacoesService: Resposta criar filial:', { data, error })

      if (error) throw error

      return { success: true, filial: data }
    } catch (error) {
      console.error('Erro ao criar filial:', error)
      return { success: false, error: 'Erro ao criar filial' }
    }
  }

  // Listar funcionários da organização
  async getFuncionarios(organizacaoId: string) {
    try {
      console.log('OrganizacoesService: Buscando funcionários de:', organizacaoId)
      
      const { data, error } = await supabase
        .from('funcionarios')
        .select(`
          id, nome, email, cargo, role, ativo, ultimo_login, created_at,
          organizacao_id, organizacoes(nome)
        `)
        .eq('organizacao_id', organizacaoId)
        .order('nome')

      console.log('OrganizacoesService: Resposta funcionários:', { data, error })

      if (error) throw error

      return { success: true, funcionarios: data }
    } catch (error) {
      console.error('Erro ao buscar funcionários:', error)
      return { success: false, error: 'Erro ao buscar funcionários' }
    }
  }

  // Criar funcionário com login de verdade (Auth + registro), via backend
  // (precisa da service_role key, que só pode viver no servidor)
  async criarFuncionario(funcionario: FuncionarioCreate, token?: string) {
    try {
      const response = await fetch(`${import.meta.env.VITE_API_URL}/api/admin/funcionarios`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          ...(token ? { Authorization: `Bearer ${token}` } : {})
        },
        body: JSON.stringify(funcionario)
      })

      const data = await response.json()

      if (!response.ok || !data.success) {
        return { success: false, error: data.error || 'Erro ao criar funcionário' }
      }

      return { success: true, funcionario: data.data }
    } catch (error) {
      console.error('Erro ao criar funcionário:', error)
      return { success: false, error: 'Erro ao criar funcionário' }
    }
  }

  // Atualizar dados de um funcionário (edição ou ativar/desativar)
  async atualizarFuncionario(id: string, updates: Partial<Funcionario>, token?: string) {
    try {
      const response = await fetch(`${import.meta.env.VITE_API_URL}/api/admin/funcionarios/${id}`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          ...(token ? { Authorization: `Bearer ${token}` } : {})
        },
        body: JSON.stringify(updates)
      })

      const data = await response.json()

      if (!response.ok || !data.success) {
        return { success: false, error: data.error || 'Erro ao atualizar funcionário' }
      }

      return { success: true, funcionario: data.data }
    } catch (error) {
      console.error('Erro ao atualizar funcionário:', error)
      return { success: false, error: 'Erro ao atualizar funcionário' }
    }
  }

  // Quantidade de chamados em andamento e finalizados por funcionário.
  // todasFiliais só tem efeito de verdade quando o token é de um super_admin
  // (o backend ignora o parâmetro e escopa pela própria organização caso
  // contrário) — ver verificarFuncionarioAdmin em APIS_APP.
  async buscarContagemChamados(organizacaoId: string, todasFiliais = false, token?: string) {
    try {
      const query = new URLSearchParams({ organizacao_id: organizacaoId, todas_filiais: String(todasFiliais) })
      const response = await fetch(`${import.meta.env.VITE_API_URL}/api/admin/funcionarios/contagem-chamados?${query}`, {
        headers: token ? { Authorization: `Bearer ${token}` } : {}
      })

      const data = await response.json()

      if (!response.ok || !data.success) {
        return { success: false, error: data.error || 'Erro ao buscar contagem de chamados' }
      }

      return { success: true, contagem: data.contagem }
    } catch (error) {
      console.error('Erro ao buscar contagem de chamados:', error)
      return { success: false, error: 'Erro ao buscar contagem de chamados' }
    }
  }

  // Registrar atividade do funcionário
  async registrarAtividade(
    funcionarioId: string,
    tipoAtividade: string,
    descricao: string,
    dadosExtras: any = {}
  ) {
    try {
      const { error } = await supabase
        .from('atividades_funcionarios')
        .insert([{
          funcionario_id: funcionarioId,
          tipo_atividade: tipoAtividade,
          descricao,
          dados_extras: dadosExtras,
          resultado: 'success'
        }])

      if (error) throw error

      return { success: true }
    } catch (error) {
      console.error('Erro ao registrar atividade:', error)
      return { success: false }
    }
  }
}

export const organizacoesService = new OrganizacoesService()