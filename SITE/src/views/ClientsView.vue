<template>
  <AppLayout>
    <div class="mx-auto max-w-7xl space-y-6 px-4 py-6 sm:px-6 md:px-8">
      <!-- Cabeçalho -->
      <div class="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
        <div class="min-w-0">
          <h1 class="text-2xl font-semibold tracking-tight text-dn-textPrimary sm:text-3xl">
            Clientes
          </h1>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Clientes da franquia {{ authStore.user?.filial_id }}
          </p>
        </div>
        <DnButton variant="primary" @click="abrirNovoClienteModal">
          <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
          </svg>
          Novo Cliente
        </DnButton>
      </div>

      <!-- Lista de clientes -->
      <DnCard v-if="clients.length > 0" :padded="false">
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-dn-border">
            <thead>
              <tr class="text-left text-xs font-medium uppercase tracking-wider text-dn-textSecondary">
                <th class="px-5 py-3 font-medium">Cliente</th>
                <th class="px-5 py-3 font-medium">CNPJ</th>
                <th class="px-5 py-3 font-medium">Status</th>
                <th class="px-5 py-3 font-medium">Último login</th>
                <th class="px-5 py-3"><span class="sr-only">Ações</span></th>
              </tr>
            </thead>
            <tbody class="divide-y divide-dn-border">
              <tr
                v-for="client in clients"
                :key="client.id"
                class="transition-colors hover:bg-dn-surfaceRaised"
              >
                <td class="whitespace-nowrap px-5 py-4">
                  <div class="flex items-center gap-3">
                    <div class="flex h-10 w-10 flex-shrink-0 items-center justify-center rounded-button bg-dn-surfaceRaised text-sm font-semibold text-dn-textPrimary">
                      {{ client.nome_empresa.charAt(0) }}
                    </div>
                    <div class="min-w-0">
                      <div class="text-sm font-semibold text-dn-textPrimary">{{ client.nome_empresa }}</div>
                      <div class="text-sm text-dn-textSecondary">{{ client.email }}</div>
                    </div>
                  </div>
                </td>
                <td class="whitespace-nowrap px-5 py-4 text-sm text-dn-textPrimary">
                  {{ formatCnpj(client.cnpj) }}
                </td>
                <td class="whitespace-nowrap px-5 py-4">
                  <DnBadge :tone="client.is_active ? 'success' : 'danger'">
                    {{ client.is_active ? 'Ativo' : 'Inativo' }}
                  </DnBadge>
                </td>
                <td class="whitespace-nowrap px-5 py-4 text-sm text-dn-textSecondary">
                  {{ client.last_login ? formatDate(client.last_login) : 'Nunca' }}
                </td>
                <td class="whitespace-nowrap px-5 py-4">
                  <div class="flex items-center justify-end gap-2">
                    <DnButton variant="secondary" title="Gerenciar Franquias" @click="abrirFiliaisModal(client)">
                      Franquias
                    </DnButton>
                    <DnButton variant="secondary" @click="abrirEditarClienteModal(client)">
                      Editar
                    </DnButton>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </DnCard>

      <!-- Estado vazio -->
      <DnCard v-else class="text-center">
        <div class="flex flex-col items-center py-8">
          <div class="flex h-14 w-14 items-center justify-center rounded-pill bg-dn-surfaceRaised">
            <svg class="h-7 w-7 text-dn-textSecondary" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z" />
            </svg>
          </div>
          <h2 class="mt-4 text-base font-semibold text-dn-textPrimary">Nenhum cliente cadastrado</h2>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Comece cadastrando o primeiro cliente desta franquia.
          </p>
          <div class="mt-6">
            <DnButton variant="primary" @click="abrirNovoClienteModal">Novo Cliente</DnButton>
          </div>
        </div>
      </DnCard>
    </div>

    <!-- Modal de Filiais -->
    <FiliaisModal
      :is-open="filiaisModalOpen"
      :cliente="clienteSelecionado"
      @close="fecharFiliaisModal"
      @updated="loadClients"
    />

    <!-- Modal de Cliente (Criar/Editar) -->
    <ClienteModal
      :is-open="clienteModalOpen"
      :cliente="clienteParaEdicao"
      @close="fecharClienteModal"
      @saved="handleClienteSalvo"
    />
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { apiService } from '@/services/api'
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnButton from '@/components/ui/DnButton.vue'
import DnBadge from '@/components/ui/DnBadge.vue'
import FiliaisModal from '@/components/FiliaisModal.vue'
import ClienteModal from '@/components/ClienteModal.vue'
import type { Client } from '@/types'
import { format } from 'date-fns'
import { ptBR } from 'date-fns/locale'

const authStore = useAuthStore()
const clients = ref<Client[]>([])

// Estado do modal de filiais
const filiaisModalOpen = ref(false)
const clienteSelecionado = ref<Client>({} as Client)

// Estado do modal de cliente
const clienteModalOpen = ref(false)
const clienteParaEdicao = ref<Client | null>(null)

const formatCnpj = (cnpj: string) => {
  return cnpj.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, '$1.$2.$3/$4-$5')
}

const formatDate = (dateString: string) => {
  return format(new Date(dateString), 'dd/MM/yyyy HH:mm', { locale: ptBR })
}

const loadClients = async () => {
  try {
    clients.value = await apiService.getClients(authStore.user?.filial_id || 'matriz')
  } catch (error) {
    console.error('Erro ao carregar clientes:', error)
  }
}

// Métodos do modal de filiais
const abrirFiliaisModal = (client: Client) => {
  clienteSelecionado.value = client
  filiaisModalOpen.value = true
}

const fecharFiliaisModal = () => {
  filiaisModalOpen.value = false
  clienteSelecionado.value = {} as Client
}

// Métodos do modal de cliente
const abrirNovoClienteModal = () => {
  clienteParaEdicao.value = null
  clienteModalOpen.value = true
}

const abrirEditarClienteModal = (client: Client) => {
  clienteParaEdicao.value = client
  clienteModalOpen.value = true
}

const fecharClienteModal = () => {
  clienteModalOpen.value = false
  clienteParaEdicao.value = null
}

const handleClienteSalvo = () => {
  loadClients()
  fecharClienteModal()
}

onMounted(() => {
  loadClients()
})
</script>