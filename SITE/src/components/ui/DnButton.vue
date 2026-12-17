<script setup lang="ts">
const props = withDefaults(
  defineProps<{
    variant?: 'primary' | 'secondary' | 'danger'
    disabled?: boolean
    type?: 'button' | 'submit'
  }>(),
  {
    variant: 'primary',
    disabled: false,
    type: 'button',
  }
)

const emit = defineEmits<{ click: [e: MouseEvent] }>()

function handleClick(event: MouseEvent) {
  if (props.disabled) return
  emit('click', event)
}
</script>

<template>
  <button
    :type="type"
    :disabled="disabled"
    :class="[
      'inline-flex items-center justify-center gap-2 rounded-button px-4 py-2 text-sm font-medium transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-dn-action/40 disabled:cursor-not-allowed disabled:opacity-40',
      variant === 'primary' && 'bg-dn-action text-dn-onAction hover:bg-black/85 active:bg-black/75',
      variant === 'secondary' && 'border border-dn-border bg-transparent text-dn-textPrimary hover:bg-dn-surfaceRaised',
      variant === 'danger' && 'bg-danger-500 text-white hover:bg-danger-600',
    ]"
    @click="handleClick"
  >
    <slot />
  </button>
</template>
