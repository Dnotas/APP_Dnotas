<template>
  <DnModal :modelValue="isOpen" @update:modelValue="(v: boolean) => { if (!v) fechar() }">
    <div class="pr-2">
      <h3 class="text-lg font-semibold text-dn-textPrimary">
        Franquias de {{ cliente.nome_empresa }}
      </h3>
      <p class="mt-1 text-sm text-dn-textSecondary">
        CNPJ Matriz: {{ formatarCnpj(cliente.cnpj) }}
      </p>
    </div>

    <!-- Loading -->
    <div v-if="loading" class="py-10 text-center">
      <div class="mx-auto h-8 w-8 animate-spin rounded-full border-2 border-dn-border border-t-dn-action"></div>
      <p class="mt-3 text-sm text-dn-textSecondary">Carregando franquias...</p>
    </div>

    <div v-else class="mt-5 space-y-6">
      <!-- Nova franquia -->
      <form class="rounded-card border border-dn-border bg-dn-surfaceRaised p-4" @submit.prevent="adicionarFilial">
        <h4 class="mb-4 text-sm font-semibold text-dn-textPrimary">Adicionar nova franquia</h4>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <DnInput
            v-model="novaFilial.cnpj"
            label="CNPJ da Franquia *"
            type="text"
            placeholder="00.000.000/0000-00"
            maxlength="18"
            required
            :error="cnpjError"
            @input="formatarCnpjInput"
          />
          <DnInput
            v-model="novaFilial.nome"
            label="Nome da Franquia *"
            type="text"
            placeholder="Ex: Franquia Shopping Center"
            required
          />
          <DnInput v-model="novaFilial.telefone" label="Telefone" type="text" placeholder="(11) 99999-9999" />
          <DnInput v-model="novaFilial.email" label="Email" type="email" placeholder="franquia@empresa.com" />
          <div class="sm:col-span-2">
            <DnInput v-model="novaFilial.endereco" label="Endereço" type="text" placeholder="Rua, número, bairro, cidade" />
          </div>
          <div class="sm:col-span-2">
            <DnButton variant="primary" type="submit" :disabled="salvandoFilial">
              {{ salvandoFilial ? 'Adicionando...' : 'Adicionar Franquia' }}
            </DnButton>
          </div>
        </div>
      </form>

      <!-- Lista de franquias -->
      <div>
        <h4 class="mb-3 text-sm font-semibold text-dn-textPrimary">
          Franquias cadastradas ({{ filiais.length }})
        </h4>

        <div v-if="filiais.length === 0" class="rounded-card border border-dashed border-dn-border py-8 text-center">
          <p class="text-sm text-dn-textPrimary">Nenhuma franquia cadastrada</p>
          <p class="mt-1 text-xs text-dn-textSecondary">Use o formulário acima para adicionar a primeira franquia</p>
        </div>

        <ul v-else class="divide-y divide-dn-border rounded-card border border-dn-border">
          <li
            v-for="filial in filiais"
            :key="filial.cnpj"
            class="flex flex-col gap-3 px-4 py-3 sm:flex-row sm:items-center sm:justify-between"
          >
            <div class="flex min-w-0 items-center gap-3">
              <DnBadge :tone="filial.tipo === 'matriz' ? 'neutral' : 'success'">
                {{ filial.tipo === 'matriz' ? 'Matriz' : 'Franquia' }}
              </DnBadge>
              <div class="min-w-0">
                <div class="truncate text-sm font-semibold text-dn-textPrimary">{{ filial.nome }}</div>
                <div class="text-sm text-dn-textSecondary">{{ formatarCnpj(filial.cnpj) }}</div>
              </div>
            </div>

            <div v-if="filial.tipo === 'filial'" class="flex items-center gap-2">
              <DnBadge :tone="filial.ativo ? 'success' : 'danger'">
                {{ filial.ativo ? 'Ativo' : 'Inativo' }}
              </DnBadge>
              <DnButton variant="secondary" @click="toggleFilial(filial)">
                {{ filial.ativo ? 'Desativar' : 'Ativar' }}
              </DnButton>
              <DnButton variant="secondary" class="text-danger-600" @click="removerFilial(filial)">
                Remover
              </DnButton>
            </div>
          </li>
        </ul>
      </div>
    </div>

    <template #footer>
      <DnButton variant="secondary" @click="fechar">Fechar</DnButton>
    </template>
  </DnModal>
</template>

<script setup lang="ts">
import { ref, watch, computed } from 'vue'
import { clientFiliaisService } from '@/services/client-filiais'
import type { Client } from '@/types'
import DnModal from '@/components/ui/DnModal.vue'
import DnInput from '@/components/ui/DnInput.vue'
import DnButton from '@/components/ui/DnButton.vue'
import DnBadge from '@/components/ui/DnBadge.vue'

interface Props {
  isOpen: boolean
  cliente: Client
}

interface Emits {
  (e: 'close'): void
  (e: 'updated'): void
}

const props = defineProps<Props>()
const emit = defineEmits<Emits>()

// Estado
const loading = ref(false)
const salvandoFilial = ref(false)
const cnpjError = ref('')

// Dados
const filiais = ref<Array<{
  cnpj: string
  nome: string
  tipo: 'matriz' | 'filial'
  ativo: boolean
}>>([])

const novaFilial = ref({
  cnpj: '',
  nome: '',
  telefone: '',
  email: '',
  endereco: ''
})

// Computed
const formatarCnpj = (cnpj: string) => {
  return clientFiliaisService.formatarCnpj(cnpj)
}

// Watchers
watch(() => props.isOpen, async (isOpen) => {
  if (isOpen) {
    await carregarFiliais()
  } else {
    resetForm()
  }
})

// Métodos
const carregarFiliais = async () => {
  loading.value = true
  try {
    const response = await clientFiliaisService.getFiliais(props.cliente.cnpj)
    filiais.value = response.filiais || []
    console.log('✅ Filiais carregadas:', filiais.value)
  } catch (error) {
    console.error('❌ Erro ao carregar filiais:', error)
    // Toast de erro aqui
  } finally {
    loading.value = false
  }
}

const formatarCnpjInput = (event: Event) => {
  const input = event.target as HTMLInputElement
  let value = input.value.replace(/\D/g, '')
  
  // Formatar CNPJ
  if (value.length <= 14) {
    value = value.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, '$1.$2.$3/$4-$5')
    novaFilial.value.cnpj = value
  }
  
  // Limpar erro
  cnpjError.value = ''
}

const validarCnpj = async (cnpj: string): Promise<boolean> => {
  const cnpjLimpo = clientFiliaisService.limparCnpj(cnpj)
  
  // Validar formato
  if (!clientFiliaisService.validarCnpj(cnpj)) {
    cnpjError.value = 'CNPJ inválido'
    return false
  }
  
  // Verificar se não é igual à matriz
  if (cnpjLimpo === clientFiliaisService.limparCnpj(props.cliente.cnpj)) {
    cnpjError.value = 'CNPJ não pode ser igual ao da matriz'
    return false
  }
  
  // Verificar se já existe
  try {
    const resultado = await clientFiliaisService.buscarCnpj(cnpjLimpo)
    if (resultado.found) {
      cnpjError.value = `CNPJ já cadastrado como ${resultado.tipo}`
      return false
    }
  } catch (error) {
    console.error('Erro ao validar CNPJ:', error)
  }
  
  return true
}

const adicionarFilial = async () => {
  if (!await validarCnpj(novaFilial.value.cnpj)) {
    return
  }
  
  salvandoFilial.value = true
  try {
    await clientFiliaisService.adicionarFilial({
      matriz_cnpj: clientFiliaisService.limparCnpj(props.cliente.cnpj),
      filial_cnpj: clientFiliaisService.limparCnpj(novaFilial.value.cnpj),
      filial_nome: novaFilial.value.nome,
      endereco: novaFilial.value.endereco || undefined,
      telefone: novaFilial.value.telefone || undefined,
      email: novaFilial.value.email || undefined
    })
    
    // Recarregar lista
    await carregarFiliais()
    
    // Limpar formulário
    resetForm()
    
    // Notificar pai
    emit('updated')
    
    console.log('✅ Filial adicionada com sucesso')
    
  } catch (error) {
    console.error('❌ Erro ao adicionar filial:', error)
    // Toast de erro aqui
  } finally {
    salvandoFilial.value = false
  }
}

const toggleFilial = async (filial: any) => {
  // Implementar toggle ativo/inativo
  console.log('Toggle filial:', filial)
}

const removerFilial = async (filial: any) => {
  if (confirm(`Tem certeza que deseja remover a filial "${filial.nome}"?`)) {
    // Implementar remoção
    console.log('Remover filial:', filial)
  }
}

const resetForm = () => {
  novaFilial.value = {
    cnpj: '',
    nome: '',
    telefone: '',
    email: '',
    endereco: ''
  }
  cnpjError.value = ''
}

const fechar = () => {
  emit('close')
}
</script>