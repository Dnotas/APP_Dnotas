<script setup lang="ts">
defineProps<{
  tabs: { value: string; label: string; count?: number }[]
  modelValue: string
}>()

const emit = defineEmits<{ 'update:modelValue': [value: string] }>()
</script>

<template>
  <div class="flex items-center gap-1 border-b border-dn-border" role="tablist">
    <button
      v-for="tab in tabs"
      :key="tab.value"
      type="button"
      role="tab"
      :aria-selected="tab.value === modelValue ? 'true' : 'false'"
      class="relative flex items-center gap-2 px-4 py-2.5 text-sm font-medium transition-colors"
      :class="tab.value === modelValue ? 'text-dn-textPrimary' : 'text-dn-textSecondary hover:text-dn-textPrimary'"
      @click="emit('update:modelValue', tab.value)"
    >
      {{ tab.label }}
      <span
        v-if="tab.count !== undefined"
        class="rounded-pill px-1.5 py-0.5 text-xs"
        :class="tab.value === modelValue ? 'bg-dn-action text-dn-onAction' : 'bg-dn-surfaceRaised text-dn-textSecondary'"
      >{{ tab.count }}</span>
      <span
        v-if="tab.value === modelValue"
        class="absolute inset-x-0 -bottom-px h-0.5 rounded-full bg-dn-action"
      />
    </button>
  </div>
</template>
