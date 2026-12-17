<template>
  <div class="flex min-h-screen items-center justify-center bg-dn-bg p-6">
    <div class="w-full max-w-sm">
      <div class="mb-8 flex flex-col items-center text-center">
        <div class="mb-4 flex h-12 w-12 items-center justify-center rounded-button bg-dn-action">
          <span class="text-xs font-bold tracking-wider text-dn-onAction">DN</span>
        </div>
        <h1 class="text-xl font-semibold text-dn-textPrimary">DNOTAS</h1>
        <p class="mt-1 text-sm text-dn-textSecondary">Acesse o painel administrativo</p>
      </div>

      <DnCard>
        <form @submit.prevent="handleLogin" class="space-y-5">
          <DnInput
            v-model="email"
            label="Email"
            type="email"
            placeholder="admin@dnotas.com"
          />

          <DnInput
            v-model="password"
            label="Senha"
            type="password"
            placeholder="••••••••"
          />

          <div
            v-if="authStore.error"
            class="rounded-button border border-danger-500/20 bg-danger-50 px-3 py-2 text-sm text-danger-600"
          >
            {{ authStore.error }}
          </div>

          <!-- Submit oculto: mantém o Enter enviando o formulário (DnButton é type="button") -->
          <button type="submit" class="hidden" aria-hidden="true" tabindex="-1"></button>

          <DnButton
            variant="primary"
            :disabled="authStore.isLoading"
            class="w-full"
            @click="handleLogin"
          >
            {{ authStore.isLoading ? 'Entrando...' : 'Entrar no sistema' }}
          </DnButton>
        </form>
      </DnCard>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { funcionariosService } from '@/services/funcionarios'
import DnButton from '@/components/ui/DnButton.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnInput from '@/components/ui/DnInput.vue'

const router = useRouter()
const authStore = useAuthStore()

const email = ref('')
const password = ref('')

const handleLogin = async () => {
  authStore.clearError()
  
  // Login simplificado - sem seleção de filial
  const success = await authStore.login(email.value, password.value)
  
  if (success) {
    // Redirecionar para dashboard simples
    router.push('/dashboard')
  }
}
</script>