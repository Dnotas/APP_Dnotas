<template>
  <AppLayout>
    <div class="mx-auto max-w-7xl space-y-6 px-4 py-6 sm:px-6 md:px-8">
      <!-- Cabeçalho -->
      <div class="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
        <div class="min-w-0">
          <h1 class="text-2xl font-semibold tracking-tight text-dn-textPrimary sm:text-3xl">
            Gestão de Funcionários
          </h1>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Gerencie funcionários de todas as filiais
          </p>
        </div>
        <DnButton variant="primary" @click="showCreateModal = true">
          <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
          </svg>
          Novo Funcionário
        </DnButton>
      </div>

      <!-- Filtros -->
      <DnCard>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-4 sm:items-end">
          <DnInput
            id="search"
            v-model="searchTerm"
            label="Buscar"
            placeholder="Nome ou email..."
          />
          <label class="block">
            <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Filial</span>
            <select
              id="filial"
              v-model="filialFilter"
              class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
            >
              <option value="">Todas</option>
              <option v-for="filial in filiais" :key="filial.id" :value="filial.id">
                {{ filial.nome }}
              </option>
            </select>
          </label>
          <label class="block">
            <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Função</span>
            <select
              id="role"
              v-model="roleFilter"
              class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
            >
              <option value="">Todas</option>
              <option value="super_admin">Dono</option>
              <option value="admin">Administrador</option>
              <option value="manager">Gerente</option>
              <option value="operator">Operador</option>
            </select>
          </label>
          <DnButton variant="secondary" class="w-full" @click="loadFuncionarios">
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15" />
            </svg>
            Atualizar
          </DnButton>
        </div>
      </DnCard>

      <!-- Lista de funcionários -->
      <DnCard v-if="filteredFuncionarios.length > 0" :padded="false">
        <ul class="divide-y divide-dn-border">
          <li
            v-for="funcionario in filteredFuncionarios"
            :key="funcionario.id"
            class="flex flex-col gap-4 px-5 py-4 transition-colors hover:bg-dn-surfaceRaised sm:flex-row sm:items-center sm:justify-between"
          >
            <div class="flex min-w-0 items-center gap-4">
              <div class="flex h-10 w-10 flex-shrink-0 items-center justify-center rounded-pill bg-dn-surfaceRaised text-sm font-semibold text-dn-textPrimary">
                {{ funcionario.nome.charAt(0).toUpperCase() }}
              </div>
              <div class="min-w-0">
                <div class="flex flex-wrap items-center gap-2">
                  <span class="truncate text-sm font-semibold text-dn-textPrimary">{{ funcionario.nome }}</span>
                  <DnBadge :tone="getRoleTone(funcionario.role)">
                    {{ getRoleLabel(funcionario.role) }}
                  </DnBadge>
                  <DnBadge :tone="funcionario.ativo ? 'success' : 'neutral'">
                    {{ funcionario.ativo ? 'Ativo' : 'Inativo' }}
                  </DnBadge>
                </div>
                <div class="mt-0.5 text-sm text-dn-textSecondary">
                  <span>{{ funcionario.email }}</span>
                  <span v-if="funcionario.cargo" class="ml-3">{{ funcionario.cargo }}</span>
                </div>
                <div class="mt-0.5 text-sm text-dn-textSecondary">
                  <span>{{ getFilialNome(funcionario.organizacao_id) }}</span>
                  <span v-if="funcionario.ultimo_login" class="ml-3">
                    Último login: {{ formatTime(funcionario.ultimo_login) }}
                  </span>
                </div>
                <div class="mt-1.5 flex items-center gap-2">
                  <DnBadge tone="warning">Em andamento: {{ contagemPorFuncionario[funcionario.id]?.em_andamento ?? 0 }}</DnBadge>
                  <DnBadge tone="neutral">Finalizados: {{ contagemPorFuncionario[funcionario.id]?.finalizados ?? 0 }}</DnBadge>
                </div>
              </div>
            </div>
            <div class="flex items-center gap-2">
              <DnButton variant="secondary" aria-label="Editar funcionário" @click="editFuncionario(funcionario)">
                <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z" />
                </svg>
                Editar
              </DnButton>
              <DnButton
                variant="secondary"
                :aria-label="funcionario.ativo ? 'Desativar funcionário' : 'Ativar funcionário'"
                @click="toggleFuncionarioStatus(funcionario)"
              >
                <svg v-if="funcionario.ativo" class="h-4 w-4 text-danger-600" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M18.364 18.364A9 9 0 005.636 5.636m12.728 12.728L5.636 5.636m12.728 12.728L18.364 5.636" />
                </svg>
                <svg v-else class="h-4 w-4 text-success-600" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                {{ funcionario.ativo ? 'Desativar' : 'Ativar' }}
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
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197m13.5-9a2.5 2.5 0 11-5 0 2.5 2.5 0 015 0z" />
            </svg>
          </div>
          <h2 class="mt-4 text-base font-semibold text-dn-textPrimary">Nenhum funcionário encontrado</h2>
          <p class="mt-1 text-sm text-dn-textSecondary">
            Ajuste a busca ou os filtros, ou comece criando um novo funcionário.
          </p>
          <div class="mt-6">
            <DnButton variant="primary" @click="showCreateModal = true">
              Novo Funcionário
            </DnButton>
          </div>
        </div>
      </DnCard>
    </div>

    <!-- Modal de criação/edição -->
    <DnModal :modelValue="showCreateModal || showEditModal" @update:modelValue="(v: boolean) => { if (!v) closeModal() }">
      <h3 class="text-lg font-semibold text-dn-textPrimary">
        {{ showCreateModal ? 'Novo Funcionário' : 'Editar Funcionário' }}
      </h3>
      <form id="funcionario-form" class="mt-5 space-y-4" @submit.prevent="saveFuncionario">
        <DnInput id="nome" v-model="formData.nome" label="Nome completo *" type="text" required placeholder="Nome completo" />
        <DnInput id="email" v-model="formData.email" label="Email *" type="email" required placeholder="email@exemplo.com" />
        <DnInput id="cargo" v-model="formData.cargo" label="Cargo *" type="text" required placeholder="Atendente, Analista, Gerente..." />
        <label class="block">
          <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Filial *</span>
          <select
            id="organizacao_id"
            v-model="formData.organizacao_id"
            required
            class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
          >
            <option value="">Selecione a filial</option>
            <option v-for="filial in filiais" :key="filial.id" :value="filial.id">
              {{ filial.nome }}
            </option>
          </select>
        </label>
        <label class="block">
          <span class="mb-1.5 block text-sm font-medium text-dn-textPrimary">Função *</span>
          <select
            id="form-role"
            v-model="formData.role"
            required
            class="w-full rounded-button border border-dn-border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary transition-colors focus:border-dn-action focus:outline-none focus:ring-2 focus:ring-dn-action/15"
          >
            <option value="operator">Operador</option>
            <option value="manager">Gerente</option>
            <option value="admin">Administrador</option>
            <option value="super_admin">Dono (vê todas as filiais)</option>
          </select>
        </label>
        <DnInput
          v-if="showCreateModal"
          id="senha"
          v-model="formData.senha"
          label="Senha *"
          type="password"
          :required="showCreateModal"
          minlength="6"
          placeholder="Mínimo 6 caracteres"
        />
      </form>
      <template #footer>
        <DnButton variant="secondary" @click="closeModal">Cancelar</DnButton>
        <DnButton type="submit" variant="primary" form="funcionario-form" :disabled="isLoading">
          {{ isLoading ? 'Salvando...' : (showCreateModal ? 'Criar' : 'Salvar') }}
        </DnButton>
      </template>
    </DnModal>
  </AppLayout>
</template>

<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { organizacoesService, type Funcionario } from '@/services/organizacoes'
import { useAuthStore } from '@/stores/auth'
import AppLayout from '@/components/AppLayout.vue'
import DnCard from '@/components/ui/DnCard.vue'
import DnButton from '@/components/ui/DnButton.vue'
import DnModal from '@/components/ui/DnModal.vue'
import DnInput from '@/components/ui/DnInput.vue'
import DnBadge from '@/components/ui/DnBadge.vue'
import { formatDistanceToNow } from 'date-fns'
import { ptBR } from 'date-fns/locale'

const router = useRouter()
const authStore = useAuthStore()

const funcionarios = ref([])
const filiais = ref([])
const contagemPorFuncionario = ref<Record<string, { em_andamento: number; finalizados: number }>>({})
const searchTerm = ref('')
const filialFilter = ref('')
const roleFilter = ref('')
const showCreateModal = ref(false)
const showEditModal = ref(false)
const isLoading = ref(false)
const editingFuncionario = ref<Funcionario | null>(null)

const formData = ref({
  nome: '',
  email: '',
  cargo: '',
  organizacao_id: '',
  role: 'operator',
  senha: ''
})

const filteredFuncionarios = computed(() => {
  let filtered = funcionarios.value

  if (searchTerm.value) {
    const term = searchTerm.value.toLowerCase()
    filtered = filtered.filter(func =>
      func.nome.toLowerCase().includes(term) ||
      func.email.toLowerCase().includes(term)
    )
  }

  if (filialFilter.value) {
    filtered = filtered.filter(func => func.organizacao_id === filialFilter.value)
  }

  if (roleFilter.value) {
    filtered = filtered.filter(func => func.role === roleFilter.value)
  }

  return filtered
})

const getRoleTone = (role: string) => {
  const tones = {
    'super_admin': 'danger',
    'admin': 'danger',
    'manager': 'warning',
    'operator': 'neutral'
  }
  return tones[role] || 'neutral'
}

const getRoleLabel = (role: string) => {
  const labels = {
    'super_admin': 'Dono',
    'admin': 'Administrador',
    'manager': 'Gerente',
    'operator': 'Operador'
  }
  return labels[role] || 'Operador'
}

const getFilialNome = (organizacaoId: string) => {
  const filial = filiais.value.find(f => f.id === organizacaoId)
  return filial ? filial.nome : 'Filial não encontrada'
}

const formatTime = (dateString: string) => {
  return formatDistanceToNow(new Date(dateString), {
    addSuffix: true,
    locale: ptBR
  })
}

const loadFiliais = async () => {
  try {
    const response = await organizacoesService.getOrganizacoes()
    if (response.success) {
      filiais.value = response.organizacoes
    }
  } catch (error) {
    console.error('Erro ao carregar filiais:', error)
  }
}

const loadFuncionarios = async () => {
  try {
    console.log('FuncionariosView: Carregando funcionários...')

    // Carregar funcionários de todas as organizações
    const allFuncionarios = []

    for (const filial of filiais.value) {
      const response = await organizacoesService.getFuncionarios(filial.id)
      if (response.success) {
        allFuncionarios.push(...response.funcionarios)
      }
    }

    funcionarios.value = allFuncionarios
    console.log('FuncionariosView: Funcionários carregados:', funcionarios.value)
  } catch (error) {
    console.error('FuncionariosView: Erro ao carregar funcionários:', error)
  }
}

// O dono (super_admin da matriz) acompanha os chamados de todas as
// filiais; os demais administradores veem só a própria organização.
const loadContagemChamados = async () => {
  const user = authStore.user
  if (!user?.organizacao_id) return

  const todasFiliais = user.organizacao_id === 'matriz-master' && user.role === 'super_admin'
  const response = await organizacoesService.buscarContagemChamados(
    user.organizacao_id,
    todasFiliais,
    authStore.token || undefined
  )
  if (response.success) {
    contagemPorFuncionario.value = response.contagem
  }
}

const editFuncionario = (funcionario) => {
  editingFuncionario.value = funcionario
  formData.value = {
    nome: funcionario.nome,
    email: funcionario.email,
    cargo: funcionario.cargo,
    organizacao_id: funcionario.organizacao_id,
    role: funcionario.role,
    senha: ''
  }
  showEditModal.value = true
}

const toggleFuncionarioStatus = async (funcionario) => {
  try {
    isLoading.value = true
    const response = await organizacoesService.atualizarFuncionario(
      funcionario.id,
      { ativo: !funcionario.ativo },
      authStore.token || undefined
    )
    if (response.success) {
      funcionario.ativo = !funcionario.ativo
    } else {
      console.error('Erro ao alterar status:', response.error)
    }
  } catch (error) {
    console.error('Erro ao alterar status:', error)
  } finally {
    isLoading.value = false
  }
}

const saveFuncionario = async () => {
  try {
    isLoading.value = true

    if (showCreateModal.value) {
      const response = await organizacoesService.criarFuncionario(formData.value, authStore.token || undefined)
      if (response.success) {
        await loadFuncionarios()
        closeModal()
      } else {
        console.error('Erro ao criar funcionário:', response.error)
      }
    } else if (editingFuncionario.value) {
      const { senha: _senha, ...updates } = formData.value
      const response = await organizacoesService.atualizarFuncionario(
        editingFuncionario.value.id,
        updates,
        authStore.token || undefined
      )
      if (response.success) {
        await loadFuncionarios()
        closeModal()
      } else {
        console.error('Erro ao editar funcionário:', response.error)
      }
    }
  } catch (error) {
    console.error('Erro ao salvar funcionário:', error)
  } finally {
    isLoading.value = false
  }
}

const closeModal = () => {
  showCreateModal.value = false
  showEditModal.value = false
  editingFuncionario.value = null
  formData.value = {
    nome: '',
    email: '',
    cargo: '',
    organizacao_id: '',
    role: 'operator',
    senha: ''
  }
}

onMounted(async () => {
  await loadFiliais()
  await loadFuncionarios()
  await loadContagemChamados()
})
</script>
