<script setup>
defineProps({
  edge: {
    type: String,
    required: true,
    validator: value => ['start', 'end'].includes(value),
  },
  isResizing: { type: Boolean, default: false },
});

const emit = defineEmits(['resizeStart', 'reset']);
</script>

<template>
  <div
    class="hidden md:block absolute top-0 h-full w-1 cursor-col-resize z-20 group"
    :class="edge === 'start' ? 'start-0' : 'end-0'"
    @mousedown="emit('resizeStart', $event)"
    @touchstart="emit('resizeStart', $event)"
    @dblclick="emit('reset')"
  >
    <div
      class="absolute top-0 h-full w-px group-hover:bg-n-brand transition-colors"
      :class="[
        edge === 'start' ? 'start-0' : 'end-0',
        isResizing ? 'bg-n-brand' : 'bg-transparent',
      ]"
    />
  </div>
</template>
