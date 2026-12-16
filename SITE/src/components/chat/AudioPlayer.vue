<script setup lang="ts">
defineProps<{ url: string }>();
</script>

<template>
  <audio :src="url" controls class="max-w-full"></audio>
</template>
