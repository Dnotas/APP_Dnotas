<template>
  <AppLayout>
    <div class="mx-auto max-w-7xl space-y-8 px-4 py-8 sm:px-6 md:px-8">
      <header>
        <h1 class="text-2xl font-semibold text-dn-textPrimary">Visão geral</h1>
        <p class="mt-1 text-sm text-dn-textSecondary">
          {{ authStore.user?.organizacao_nome || 'DNOTAS' }}
        </p>
      </header>

      <!-- Estatísticas -->
      <section class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3">
        <DnCard v-for="stat in stats" :key="stat.label">
          <p class="text-3xl font-bold tabular-nums text-dn-textPrimary">{{ stat.valor }}</p>
          <p class="mt-1 text-sm text-dn-textSecondary">{{ stat.label }}</p>
        </DnCard>
      </section>

      <!-- Gestão de Filiais: somente para a matriz -->
      <section v-if="isMatriz">
        <DnCard>
          <div class="flex items-center justify-between">
            <h2 class="text-base font-semibold text-dn-textPrimary">Gestão de Filiais</h2>
            <router-link
              to="/admin/filiais"
              class="text-sm font-medium text-dn-textPrimary underline-offset-4 hover:underline"
            >
              Ver todas
            </router-link>
          </div>

          <p v-if="carregandoFiliais" class="mt-4 text-sm text-dn-textSecondary">Carregando filiais...</p>
          <p v-else-if="filiais.length === 0" class="mt-4 text-sm text-dn-textSecondary">
            Nenhuma filial cadastrada.
          </p>
          <ul v-else class="mt-4 divide-y divide-dn-border">
            <li
              v-for="filial in filiais"
              :key="filial.id"
              class="flex items-center justify-between py-3"
            >
              <span class="text-sm font-medium text-dn-textPrimary">{{ filial.nome }}</span>
              <DnBadge :tone="filial.ativo ? 'success' : 'neutral'">
                {{ filial.ativo ? 'Ativa' : 'Inativa' }}
              </DnBadge>
            </li>
          </ul>
        </DnCard>
      </section>
    </div>
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { useAtendimentoGlobal } from '@/composables/useAtendimentoGlobal'
import { criarClienteRealtime } from '@/services/supabaseRealtime'
import { organizacoesService, type Organizacao } from '@/services/organizacoes'
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnBadge from '@/components/ui/DnBadge.vue'

const authStore = useAuthStore()

// Mesma regra de filial e de matriz-admin usada em AppLayout.vue
const filialId =
  authStore.user?.organizacao_id === 'matriz-master'
    ? '11111111-1111-1111-1111-111111111111'
    : authStore.user?.organizacao_id ?? ''

const { aguardandoCount, iniciar, encerrar } = useAtendimentoGlobal(
  criarClienteRealtime(),
  filialId,
)

const isMatriz = computed(() => {
  const user = authStore.user
  return (
    user?.organizacao_id === 'matriz-master' &&
    ['admin', 'super_admin'].includes(user?.role ?? '')
  )
})

const filiais = ref<Organizacao[]>([])
const carregandoFiliais = ref(false)

const stats = computed(() => [
  { label: 'Atendimentos aguardando', valor: aguardandoCount.value },
])

onMounted(async () => {
  iniciar()
  if (!isMatriz.value) return
  carregandoFiliais.value = true
  const response = await organizacoesService.getFiliais()
  if (response.success) {
    filiais.value = response.filiais ?? []
  }
  carregandoFiliais.value = false
})

onUnmounted(() => {
  encerrar()
})
</script>
