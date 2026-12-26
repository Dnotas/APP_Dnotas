<template>
  <AppLayout>
    <div class="mx-auto max-w-7xl space-y-6 px-4 py-6 sm:px-6 md:px-8">
      <!-- Cabeçalho -->
      <div class="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
        <div class="min-w-0">
          <h1 class="text-2xl font-semibold tracking-tight text-dn-textPrimary sm:text-3xl">
            Gestão de Franquias
          </h1>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Gerencie todas as franquias da rede DNOTAS
          </p>
        </div>
        <DnButton variant="primary" @click="showCreateModal = true">
          <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
          </svg>
          Nova Franquia
        </DnButton>
      </div>

      <!-- Filtros -->
      <DnCard>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-3 sm:items-end">
          <DnInput
            id="search"
            v-model="searchTerm"
            label="Buscar"
            placeholder="Nome da franquia..."
          />
          <label class="block">
            <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Status</span>
            <select
              id="status"
              v-model="statusFilter"
              class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
            >
              <option value="">Todos</option>
              <option value="true">Ativas</option>
              <option value="false">Inativas</option>
            </select>
          </label>
          <DnButton variant="secondary" class="w-full" @click="loadFiliais">
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15" />
            </svg>
            Atualizar
          </DnButton>
        </div>
      </DnCard>

      <!-- Lista de franquias -->
      <DnCard v-if="filteredFiliais.length > 0" :padded="false">
        <ul class="divide-y divide-dn-border">
          <li
            v-for="filial in filteredFiliais"
            :key="filial.id"
            class="flex flex-col gap-4 px-5 py-4 transition-colors hover:bg-dn-surfaceRaised sm:flex-row sm:items-center sm:justify-between"
          >
            <div class="flex min-w-0 items-center gap-4">
              <div class="flex h-10 w-10 flex-shrink-0 items-center justify-center rounded-button bg-dn-surfaceRaised text-dn-textPrimary">
                <svg class="h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4" />
                </svg>
              </div>
              <div class="min-w-0">
                <div class="flex flex-wrap items-center gap-2">
                  <span class="truncate text-sm font-semibold text-dn-textPrimary">{{ filial.nome }}</span>
                  <DnBadge :tone="filial.ativo ? 'success' : 'neutral'">
                    {{ filial.ativo ? 'Ativa' : 'Inativa' }}
                  </DnBadge>
                </div>
                <div v-if="filial.codigo || filial.cnpj" class="mt-0.5 text-sm text-dn-textSecondary">
                  <span v-if="filial.codigo">Código: {{ filial.codigo }}</span>
                  <span v-if="filial.cnpj" :class="{ 'ml-3': filial.codigo }">CNPJ: {{ filial.cnpj }}</span>
                </div>
                <div v-if="filial.endereco || filial.telefone" class="mt-0.5 text-sm text-dn-textSecondary">
                  <span v-if="filial.endereco">{{ filial.endereco }}</span>
                  <span v-if="filial.telefone" :class="{ 'ml-3': filial.endereco }">{{ filial.telefone }}</span>
                </div>
              </div>
            </div>
            <div class="flex items-center gap-2">
              <DnButton variant="secondary" aria-label="Editar franquia" @click="editFilial(filial)">
                <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z" />
                </svg>
                Editar
              </DnButton>
              <DnButton
                variant="secondary"
                :aria-label="filial.ativo ? 'Desativar franquia' : 'Ativar franquia'"
                @click="toggleFilialStatus(filial)"
              >
                <svg v-if="filial.ativo" class="h-4 w-4 text-danger-600" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14L21 3m0 0h-5.5M21 3v5.5M21 3l-3.5 3.5m-4.5 4.5L10 14l-4-4" />
                </svg>
                <svg v-else class="h-4 w-4 text-success-600" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                {{ filial.ativo ? 'Desativar' : 'Ativar' }}
              </DnButton>
            </div>
          </li>
        </ul>
      </DnCard>

      <!-- Estado vazio -->
      <DnCard v-else class="text-center">
        <div class="flex flex-col items-center py-8">
          <div class="flex h-14 w-14 items-center justify-center rounded-pill bg-dn-surfaceRaised">
            <svg class="h-7 w-7 text-dn-textSecondary" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4" />
            </svg>
          </div>
          <h2 class="mt-4 text-base font-semibold text-dn-textPrimary">Nenhuma franquia encontrada</h2>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Ajuste a busca ou os filtros, ou comece criando uma nova franquia.
          </p>
          <div class="mt-6">
            <DnButton variant="primary" @click="showCreateModal = true">
              Nova Franquia
            </DnButton>
          </div>
        </div>
      </DnCard>
    </div>

    <!-- Modal de criação/edição -->
    <DnModal :modelValue="showCreateModal || showEditModal" @update:modelValue="(v: boolean) => { if (!v) closeModal() }">
      <h3 class="text-lg font-semibold text-dn-textPrimary">
        {{ showCreateModal ? 'Nova Franquia' : 'Editar Franquia' }}
      </h3>
      <form id="filial-form" class="mt-5 space-y-4" @submit.prevent="saveFilial">
        <DnInput id="nome" v-model="formData.nome" label="Nome *" type="text" required placeholder="Nome da franquia" />
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <DnInput id="codigo" v-model="formData.codigo" label="Código" type="text" placeholder="FIL001" />
          <DnInput id="cnpj" v-model="formData.cnpj" label="CNPJ" type="text" placeholder="00.000.000/0000-00" />
        </div>
        <label class="block">
          <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Endereço</span>
          <textarea
            id="endereco"
            v-model="formData.endereco"
            rows="2"
            placeholder="Endereço completo"
            class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary placeholder:text-dn-textSecondary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
          ></textarea>
        </label>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <DnInput id="telefone" v-model="formData.telefone" label="Telefone" type="text" placeholder="(11) 99999-9999" />
          <DnInput id="email" v-model="formData.email" label="Email" type="email" placeholder="contato@franquia.com" />
        </div>
        <DnInput id="responsavel" v-model="formData.responsavel" label="Responsável" type="text" placeholder="Nome do responsável" />
      </form>
      <template #footer>
        <DnButton variant="secondary" @click="closeModal">Cancelar</DnButton>
        <DnButton type="submit" variant="primary" form="filial-form" :disabled="isLoading">
          {{ isLoading ? 'Salvando...' : (showCreateModal ? 'Criar' : 'Salvar') }}
        </DnButton>
      </template>
    </DnModal>
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { organizacoesService } from '@/services/organizacoes'
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnButton from '@/components/ui/DnButton.vue'
import DnModal from '@/components/ui/DnModal.vue'
import DnInput from '@/components/ui/DnInput.vue'
import DnBadge from '@/components/ui/DnBadge.vue'

const router = useRouter()

const filiais = ref([])
const searchTerm = ref('')
const statusFilter = ref('')
const showCreateModal = ref(false)
const showEditModal = ref(false)
const isLoading = ref(false)
const editingFilial = ref(null)

const formData = ref({
  id: '',
  nome: '',
  codigo: '',
  cnpj: '',
  endereco: '',
  telefone: '',
  email: '',
  responsavel: ''
})

const filteredFiliais = computed(() => {
  let filtered = filiais.value

  if (searchTerm.value) {
    filtered = filtered.filter(filial =>
      filial.nome.toLowerCase().includes(searchTerm.value.toLowerCase())
    )
  }

  if (statusFilter.value !== '') {
    const status = statusFilter.value === 'true'
    filtered = filtered.filter(filial => filial.ativo === status)
  }

  return filtered
})

const loadFiliais = async () => {
  try {
    console.log('FiliaisView: Carregando filiais...')
    const response = await organizacoesService.getFiliais()
    if (response.success) {
      filiais.value = response.filiais
      console.log('FiliaisView: Filiais carregadas:', filiais.value)
    }
  } catch (error) {
    console.error('FiliaisView: Erro ao carregar filiais:', error)
  }
}

const editFilial = (filial) => {
  editingFilial.value = filial
  formData.value = { ...filial }
  showEditModal.value = true
}

const toggleFilialStatus = async (filial) => {
  try {
    isLoading.value = true
    // TODO: Implementar toggle status
    console.log('Toggle status filial:', filial.id)
    filial.ativo = !filial.ativo
  } catch (error) {
    console.error('Erro ao alterar status:', error)
  } finally {
    isLoading.value = false
  }
}

const saveFilial = async () => {
  try {
    isLoading.value = true

    if (showCreateModal.value) {
      // Gerar ID para nova filial
      formData.value.id = `filial_${Date.now()}`
      const response = await organizacoesService.criarFilial(formData.value)
      if (response.success) {
        await loadFiliais()
        closeModal()
      }
    } else {
      // TODO: Implementar edição
      console.log('Editar filial:', formData.value)
      closeModal()
    }
  } catch (error) {
    console.error('Erro ao salvar filial:', error)
  } finally {
    isLoading.value = false
  }
}

const closeModal = () => {
  showCreateModal.value = false
  showEditModal.value = false
  editingFilial.value = null
  formData.value = {
    id: '',
    nome: '',
    codigo: '',
    cnpj: '',
    endereco: '',
    telefone: '',
    email: '',
    responsavel: ''
  }
}

onMounted(() => {
  loadFiliais()
})
</script>
