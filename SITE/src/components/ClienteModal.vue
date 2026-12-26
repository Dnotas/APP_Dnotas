<template>
  <DnModal :modelValue="isOpen" @update:modelValue="(v: boolean) => { if (!v) fechar() }">
    <h3 class="text-lg font-semibold text-dn-textPrimary">
      {{ isEditing ? 'Editar Cliente' : 'Novo Cliente' }}
    </h3>

    <!-- Loading -->
    <div v-if="loading" class="py-10 text-center">
      <div class="mx-auto h-8 w-8 animate-spin rounded-full border-2 border-dn-border border-t-dn-action"></div>
      <p class="mt-3 text-sm text-dn-textSecondary">{{ isEditing ? 'Carregando dados...' : 'Salvando...' }}</p>
    </div>

    <form v-else id="cliente-form" class="mt-5 space-y-5" @submit.prevent="salvar">
      <!-- Dados básicos -->
      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2">
        <div class="sm:col-span-2">
          <DnInput v-model="form.nome_empresa" label="Nome da Empresa *" type="text" required />
        </div>
        <DnInput
          v-model="form.cnpj"
          label="CNPJ *"
          type="text"
          placeholder="00.000.000/0000-00"
          maxlength="18"
          :disabled="isEditing"
          required
          @input="formatarCnpjInput"
        />
        <p v-if="isEditing" class="text-xs text-dn-textSecondary sm:col-start-1">CNPJ não pode ser alterado</p>
        <DnInput v-model="form.email" label="Email" type="email" />
        <DnInput v-model="form.telefone" label="Telefone" type="text" placeholder="(11) 99999-9999" />
        <DnInput
          v-model="form.senha"
          label="Senha *"
          type="password"
          :required="!isEditing"
          :placeholder="isEditing ? 'Deixe em branco para manter a senha atual' : 'Digite a senha'"
        />
      </div>

      <!-- Franquias -->
      <div class="border-t border-dn-border pt-5">
        <div class="mb-4 flex items-center justify-between">
          <h4 class="text-sm font-semibold text-dn-textPrimary">Franquias</h4>
          <DnButton variant="secondary" type="button" @click="adicionarFilial">
            <svg class="h-4 w-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
            Adicionar Franquia
          </DnButton>
        </div>

        <div v-if="form.filiais.length === 0" class="rounded-card border border-dashed border-dn-border py-6 text-center">
          <p class="text-sm text-dn-textPrimary">Nenhuma franquia cadastrada</p>
          <p class="mt-1 text-xs text-dn-textSecondary">Clique em "Adicionar Franquia" para incluir franquias</p>
        </div>

        <div v-else class="space-y-3">
          <div
            v-for="(filial, index) in form.filiais"
            :key="index"
            class="rounded-card border border-dn-border bg-dn-surfaceRaised p-4"
          >
            <div class="grid grid-cols-1 items-end gap-4 sm:grid-cols-3">
              <DnInput
                v-model="filial.cnpj"
                label="CNPJ da Franquia *"
                type="text"
                placeholder="00.000.000/0000-00"
                maxlength="18"
                required
                @input="formatarCnpjFilial(index, $event)"
              />
              <DnInput
                v-model="filial.nome"
                label="Nome da Franquia *"
                type="text"
                placeholder="Ex: Franquia Shopping"
                required
              />
              <DnButton variant="secondary" type="button" class="w-full text-danger-600" @click="removerFilial(index)">
                Remover
              </DnButton>
            </div>
          </div>
        </div>
      </div>
    </form>

    <template #footer>
      <DnButton variant="secondary" type="button" @click="fechar">Cancelar</DnButton>
      <DnButton variant="primary" type="submit" form="cliente-form" :disabled="salvando">
        {{ salvando ? 'Salvando...' : (isEditing ? 'Atualizar' : 'Criar') }}
      </DnButton>
    </template>
  </DnModal>
</template>

<script setup lang="ts">
import { ref, watch, computed } from 'vue'
import type { Client } from '@/types'
import DnModal from '@/components/ui/DnModal.vue'
import DnInput from '@/components/ui/DnInput.vue'
import DnButton from '@/components/ui/DnButton.vue'

interface Props {
  isOpen: boolean
  cliente?: Client | null
}

interface Emits {
  (e: 'close'): void
  (e: 'saved'): void
}

const props = defineProps<Props>()
const emit = defineEmits<Emits>()

// Estado
const loading = ref(false)
const salvando = ref(false)

// Form data
const form = ref({
  nome_empresa: '',
  cnpj: '',
  email: '',
  telefone: '',
  senha: '',
  filiais: [] as Array<{ cnpj: string; nome: string }>
})

// Computed
const isEditing = computed(() => !!props.cliente)

// Watchers
watch(() => props.isOpen, async (isOpen) => {
  if (isOpen) {
    if (props.cliente) {
      await carregarDadosCliente()
    } else {
      resetForm()
    }
  }
})

// Métodos
const carregarDadosCliente = async () => {
  if (!props.cliente) return
  
  loading.value = true
  try {
    // Preencher dados básicos
    form.value.nome_empresa = props.cliente.nome_empresa
    form.value.cnpj = formatarCnpj(props.cliente.cnpj)
    form.value.email = props.cliente.email || ''
    form.value.telefone = props.cliente.telefone || ''
    form.value.senha = ''
    
    // Carregar filiais (implementar busca via API)
    // TODO: Buscar filiais do cliente
    form.value.filiais = []
    
  } catch (error) {
    console.error('Erro ao carregar dados do cliente:', error)
  } finally {
    loading.value = false
  }
}

const formatarCnpj = (cnpj: string) => {
  return cnpj.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, '$1.$2.$3/$4-$5')
}

const formatarCnpjInput = (event: Event) => {
  const input = event.target as HTMLInputElement
  let value = input.value.replace(/\D/g, '')
  
  if (value.length <= 14) {
    value = value.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, '$1.$2.$3/$4-$5')
    form.value.cnpj = value
  }
}

const formatarCnpjFilial = (index: number, event: Event) => {
  const input = event.target as HTMLInputElement
  let value = input.value.replace(/\D/g, '')
  
  if (value.length <= 14) {
    value = value.replace(/(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})/, '$1.$2.$3/$4-$5')
    form.value.filiais[index].cnpj = value
  }
}

const adicionarFilial = () => {
  form.value.filiais.push({
    cnpj: '',
    nome: ''
  })
}

const removerFilial = (index: number) => {
  form.value.filiais.splice(index, 1)
}

const salvar = async () => {
  salvando.value = true
  try {
    // TODO: Implementar salvamento via API
    console.log('Salvando cliente:', form.value)
    
    // Simular delay
    await new Promise(resolve => setTimeout(resolve, 1000))
    
    emit('saved')
    fechar()
    
  } catch (error) {
    console.error('Erro ao salvar cliente:', error)
  } finally {
    salvando.value = false
  }
}

const resetForm = () => {
  form.value = {
    nome_empresa: '',
    cnpj: '',
    email: '',
    telefone: '',
    senha: '',
    filiais: []
  }
}

const fechar = () => {
  emit('close')
}
</script>