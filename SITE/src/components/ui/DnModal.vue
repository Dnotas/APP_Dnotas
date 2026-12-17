<script setup lang="ts">
defineProps<{
  modelValue: boolean
}>()

const emit = defineEmits<{ 'update:modelValue': [value: boolean] }>()

function close() {
  emit('update:modelValue', false)
}
</script>

<template>
  <div v-if="modelValue" class="fixed inset-0 z-50 flex items-center justify-center p-4">
    <div
      class="absolute inset-0 bg-black/40"
      data-testid="dn-modal-close"
      @click="close"
    />
    <div class="relative z-10 max-h-[90vh] w-full max-w-md overflow-y-auto rounded-card border border-dn-border bg-dn-surface p-6 shadow-xl">
      <button
        type="button"
        class="absolute right-4 top-4 text-lg leading-none text-dn-textSecondary transition-colors hover:text-dn-textPrimary"
        aria-label="Fechar"
        @click="close"
      >
        &times;
      </button>
      <div class="pr-6">
        <slot />
      </div>
      <div v-if="$slots.footer" class="mt-5 flex justify-end gap-2 border-t border-dn-border pt-4">
        <slot name="footer" />
      </div>
    </div>
  </div>
</template>
