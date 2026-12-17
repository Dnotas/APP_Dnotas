<script setup lang="ts">
defineOptions({ inheritAttrs: false })

const model = defineModel<string>()

withDefaults(
  defineProps<{
    label?: string
    type?: string
    placeholder?: string
    error?: string
  }>(),
  {
    type: 'text',
  }
)
</script>

<template>
  <label class="block">
    <span v-if="label" class="mb-1.5 block text-sm font-medium text-dn-textPrimary">{{ label }}</span>
    <input
      v-bind="$attrs"
      v-model="model"
      :type="type"
      :placeholder="placeholder"
      class="w-full rounded-button border bg-dn-surface px-3 py-2 text-sm text-dn-textPrimary placeholder:text-dn-textSecondary transition-colors focus:outline-none focus:ring-2 focus:ring-dn-action/15"
      :class="error ? 'border-danger-500 focus:ring-danger-500/15' : 'border-dn-border focus:border-dn-action'"
    />
    <span v-if="error" class="mt-1.5 block text-sm text-danger-600">{{ error }}</span>
  </label>
</template>
