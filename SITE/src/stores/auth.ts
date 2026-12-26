import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { organizacoesService, supabase, type Funcionario } from '@/services/organizacoes'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<Funcionario | null>(null)
  const token = ref<string | null>(null)
  const isLoading = ref(false)
  const error = ref<string | null>(null)

  const isAuthenticated = computed(() => !!user.value)

  // O access_token do Supabase Auth dura só 1h. O authStore é quem persiste
  // a sessão (o cliente Supabase roda com persistSession: false), então sem
  // isso aqui o token guardado em auth_token nunca é renovado — toda ação
  // que exige token (criar funcionário, contagem de chamados, etc.) passa a
  // voltar 401 silenciosamente depois de 1h logado. Reidrata a sessão real
  // do Supabase (setSession) pra autoRefreshToken conseguir renovar sozinho,
  // e escuta TOKEN_REFRESHED pra manter token/localStorage em dia.
  supabase.auth.onAuthStateChange((event, session) => {
    if (event === 'TOKEN_REFRESHED' && session?.access_token) {
      token.value = session.access_token
      localStorage.setItem('auth_token', session.access_token)
      if (session.refresh_token) {
        localStorage.setItem('auth_refresh_token', session.refresh_token)
      }
    }
  })

  const initializeAuth = () => {
    const savedUser = localStorage.getItem('auth_user')
    const savedToken = localStorage.getItem('auth_token')
    const savedRefreshToken = localStorage.getItem('auth_refresh_token')
    if (savedUser) {
      user.value = JSON.parse(savedUser)
    }
    if (savedToken) {
      token.value = savedToken
    }
    if (savedToken && savedRefreshToken) {
      supabase.auth.setSession({ access_token: savedToken, refresh_token: savedRefreshToken })
    }
  }

  const login = async (email: string, password: string) => {
    try {
      isLoading.value = true
      error.value = null

      console.log('AuthStore: Tentando login com Supabase:', email)
      const response = await organizacoesService.login(email, password)
      console.log('AuthStore: Resposta do login:', { success: response.success, error: response.error })

      if (response.success && response.funcionario) {
        user.value = response.funcionario
        token.value = response.token || null
        localStorage.setItem('auth_user', JSON.stringify(response.funcionario))
        if (token.value) localStorage.setItem('auth_token', token.value)
        if (response.refreshToken) {
          localStorage.setItem('auth_refresh_token', response.refreshToken)
          if (token.value) {
            supabase.auth.setSession({ access_token: token.value, refresh_token: response.refreshToken })
          }
        }

        console.log('AuthStore: Login realizado com sucesso:', response.funcionario)
        return true
      } else {
        error.value = response.error || 'Erro ao fazer login'
        console.error('AuthStore: Erro no login:', response.error)
        return false
      }
    } catch (err) {
      error.value = 'Erro de conexão'
      console.error('AuthStore: Erro de conexão:', err)
      return false
    } finally {
      isLoading.value = false
    }
  }

  const logout = async () => {
    // Logout do Supabase Auth
    await organizacoesService.logout()

    user.value = null
    token.value = null
    error.value = null
    localStorage.removeItem('auth_user')
    localStorage.removeItem('auth_token')
    localStorage.removeItem('auth_refresh_token')
  }

  const clearError = () => {
    error.value = null
  }

  return {
    user,
    token,
    isLoading,
    error,
    isAuthenticated,
    initializeAuth,
    login,
    logout,
    clearError
  }
})