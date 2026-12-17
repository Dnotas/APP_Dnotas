<template>
  <div class="flex h-screen bg-dn-bg text-dn-textPrimary font-inter">
    <!-- Overlay mobile -->
    <div
      v-if="sidebarOpen"
      class="fixed inset-0 z-30 bg-black/30 md:hidden"
      @click="sidebarOpen = false"
    />

    <!-- Sidebar -->
    <aside
      class="fixed inset-y-0 left-0 z-40 flex w-64 flex-col border-r border-dn-border bg-dn-surface transition-transform duration-200 md:static md:translate-x-0"
      :class="sidebarOpen ? 'translate-x-0' : '-translate-x-full'"
    >
      <!-- Logo -->
      <div class="flex h-16 shrink-0 items-center px-6">
        <span class="text-lg font-bold tracking-widest text-black">DNOTAS</span>
      </div>

      <!-- Navegação -->
      <nav class="flex-1 space-y-1 overflow-y-auto px-3 py-4">
        <router-link
          v-for="item in navigation"
          :key="item.name"
          :to="item.href"
          class="group flex items-center gap-3 rounded-button px-3 py-2.5 text-sm font-medium transition-colors"
          :class="
            route.name === item.name
              ? 'bg-dn-surfaceRaised text-dn-textPrimary'
              : 'text-dn-textSecondary hover:bg-dn-surfaceRaised hover:text-dn-textPrimary'
          "
          @click="sidebarOpen = false"
        >
          <component :is="item.icon" class="h-5 w-5 shrink-0" aria-hidden="true" />
          <span class="flex-1">{{ item.label }}</span>
          <span
            v-if="item.name === 'chat' && aguardandoCount > 0"
            class="inline-flex min-w-[1.5rem] items-center justify-center"
          >
            <DnBadge tone="danger">{{ aguardandoCount }}</DnBadge>
          </span>
        </router-link>
      </nav>

      <!-- Usuário -->
      <div class="shrink-0 border-t border-dn-border p-3">
        <div class="flex items-center gap-3 rounded-card p-2">
          <DnAvatar :nome="authStore.user?.nome || 'Usuário'" />
          <div class="min-w-0 flex-1">
            <p class="truncate text-sm font-medium text-dn-textPrimary">
              {{ authStore.user?.nome || 'Usuário' }}
            </p>
            <p class="truncate text-xs capitalize text-dn-textSecondary">
              {{ authStore.user?.organizacao_nome || 'DNOTAS' }}
            </p>
          </div>
          <button
            type="button"
            class="rounded-button p-2 text-dn-textSecondary transition-colors hover:bg-dn-surfaceRaised hover:text-danger-600"
            title="Sair"
            @click="handleLogout"
          >
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1" />
            </svg>
            <span class="sr-only">Sair</span>
          </button>
        </div>
      </div>
    </aside>

    <!-- Conteúdo principal -->
    <div class="flex min-w-0 flex-1 flex-col overflow-hidden">
      <!-- Topbar -->
      <header class="flex h-16 shrink-0 items-center gap-4 border-b border-dn-border bg-dn-surface px-4 md:px-6">
        <button
          type="button"
          class="rounded-button p-2 text-dn-textSecondary transition-colors hover:bg-dn-surfaceRaised hover:text-dn-textPrimary md:hidden"
          @click="sidebarOpen = true"
        >
          <span class="sr-only">Abrir menu</span>
          <MenuIcon class="h-6 w-6" aria-hidden="true" />
        </button>

        <!-- Busca -->
        <div class="relative max-w-md flex-1">
          <SearchIcon
            class="pointer-events-none absolute left-3 top-1/2 h-5 w-5 -translate-y-1/2 text-dn-textSecondary"
            aria-hidden="true"
          />
          <input
            v-model="searchQuery"
            type="search"
            placeholder="Buscar clientes, mensagens..."
            class="block w-full rounded-button border border-dn-border bg-dn-bg py-2 pl-10 pr-3 text-sm text-dn-textPrimary placeholder-dn-textSecondary focus:border-black focus:outline-none"
          />
        </div>

        <div class="ml-auto flex items-center gap-3">
          <!-- Notificações: contagem real de atendimentos aguardando -->
          <button
            type="button"
            class="relative rounded-button p-2 text-dn-textSecondary transition-colors hover:bg-dn-surfaceRaised hover:text-dn-textPrimary"
            title="Atendimentos aguardando"
            @click="router.push('/chat')"
          >
            <span class="sr-only">Notificações</span>
            <BellIcon class="h-6 w-6" aria-hidden="true" />
            <span
              v-if="aguardandoCount > 0"
              class="absolute -right-1 -top-1 flex h-5 min-w-[1.25rem] items-center justify-center rounded-pill bg-danger-500 px-1 text-xs font-semibold text-white"
            >
              {{ aguardandoCount }}
            </span>
          </button>

          <!-- Status estático -->
          <div class="flex items-center gap-2 rounded-pill bg-success-50 px-3 py-1.5">
            <span class="h-2 w-2 rounded-full bg-success-500" />
            <span class="text-xs font-medium text-success-600">Online</span>
          </div>
        </div>
      </header>

      <!-- Página -->
      <main class="relative flex-1 overflow-y-auto bg-dn-bg focus:outline-none">
        <slot />
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, onUnmounted, provide } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { useAtendimentoGlobal } from '@/composables/useAtendimentoGlobal'
import { criarClienteRealtime } from '@/services/supabaseRealtime'
import DnBadge from '@/components/ui/DnBadge.vue'
import DnAvatar from '@/components/ui/DnAvatar.vue'
import {
  MenuIcon,
  SearchIcon,
  BellIcon,
  HomeIcon,
  ChatIcon,
  UsersIcon,
  DocumentReportIcon,
  CurrencyDollarIcon,
  OfficeBuildingIcon,
  UserGroupIcon,
} from '@heroicons/vue/outline'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()

const sidebarOpen = ref(false)
const searchQuery = ref('')

// Mesma regra de filial usada em ChatView: a matriz usa a filial fixa de atendimento
const filialId =
  authStore.user?.organizacao_id === 'matriz-master'
    ? '11111111-1111-1111-1111-111111111111'
    : authStore.user?.organizacao_id ?? ''

const { aguardandoCount, iniciar, encerrar, pausarNotificacaoResposta, retomarNotificacaoResposta } =
  useAtendimentoGlobal(criarClienteRealtime(), filialId)

// Expõe a contagem e os controles de notificação para as telas filhas via
// inject, sem nova prop no slot (usado por ChatView pra pausar a
// notificação genérica de "cliente respondeu" enquanto o chat está aberto).
provide('atendimentoGlobal', { aguardandoCount, pausarNotificacaoResposta, retomarNotificacaoResposta })

onMounted(() => {
  iniciar()
})

onUnmounted(() => {
  encerrar()
})

const isMatrizAdmin = computed(() => {
  const user = authStore.user
  return (
    user?.organizacao_id === 'matriz-master' &&
    ['admin', 'super_admin'].includes(user?.role ?? '')
  )
})

const navigation = computed(() => {
  const itemChat = { name: 'chat', label: 'Atendimento', href: '/chat', icon: ChatIcon }

  if (isMatrizAdmin.value) {
    return [
      { name: 'admin-dashboard', label: 'Dashboard Admin', href: '/admin/dashboard', icon: HomeIcon },
      { name: 'admin-filiais', label: 'Gestão de Filiais', href: '/admin/filiais', icon: OfficeBuildingIcon },
      { name: 'admin-funcionarios', label: 'Funcionários', href: '/admin/funcionarios', icon: UserGroupIcon },
      itemChat,
      { name: 'clients', label: 'Clientes', href: '/clients', icon: UsersIcon },
      { name: 'reports', label: 'Relatórios', href: '/reports', icon: DocumentReportIcon },
      { name: 'financial', label: 'Financeiro', href: '/financial', icon: CurrencyDollarIcon },
    ]
  }

  return [
    { name: 'dashboard', label: 'Dashboard', href: '/dashboard', icon: HomeIcon },
    itemChat,
    { name: 'clients', label: 'Clientes', href: '/clients', icon: UsersIcon },
    { name: 'reports', label: 'Relatórios', href: '/reports', icon: DocumentReportIcon },
    { name: 'financial', label: 'Financeiro', href: '/financial', icon: CurrencyDollarIcon },
  ]
})

const handleLogout = () => {
  authStore.logout()
  router.push('/login')
}
</script>
