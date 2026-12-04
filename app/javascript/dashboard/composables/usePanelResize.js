import { computed, ref } from 'vue';
import { useEventListener, useWindowSize } from '@vueuse/core';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';

// Shared so iframes can stop swallowing the pointer while any panel is dragged
export const isPanelResizing = ref(false);

/**
 * Drag-to-resize for a panel with its handle on the start or end edge.
 * The width is saved in the UI settings. Until the first drag it is null and
 * the panel keeps its default CSS width.
 */
export function usePanelResize({
  panelRef,
  settingKey,
  handleEdge,
  minWidth,
  maxWindowRatio,
}) {
  const { uiSettings, updateUISettings } = useUISettings();
  const { width: windowWidth } = useWindowSize();
  const isRTL = useMapGetter('accounts/isRTL');

  const width = ref(uiSettings.value[settingKey] || null);
  const isResizing = ref(false);
  let startX = 0;
  let startWidth = 0;

  const clamp = value => {
    const max = Math.max(
      minWidth,
      Math.floor(windowWidth.value * maxWindowRatio)
    );
    return Math.min(Math.max(value, minWidth), max);
  };

  const panelWidth = computed(() => (width.value ? clamp(width.value) : null));

  const getClientX = event =>
    event.touches ? event.touches[0].clientX : event.clientX;

  const setResizing = value => {
    isResizing.value = value;
    isPanelResizing.value = value;
    Object.assign(document.body.style, {
      cursor: value ? 'col-resize' : '',
      userSelect: value ? 'none' : '',
    });
  };

  const onResizeStart = event => {
    startX = getClientX(event);
    startWidth = panelRef.value.offsetWidth;
    setResizing(true);
    event.preventDefault();
  };

  const onResizeMove = event => {
    if (!isResizing.value) return;
    const towardsEnd = isRTL.value
      ? startX - getClientX(event)
      : getClientX(event) - startX;
    const delta = handleEdge === 'end' ? towardsEnd : -towardsEnd;
    width.value = clamp(startWidth + delta);
  };

  const onResizeEnd = () => {
    if (!isResizing.value) return;
    setResizing(false);
    updateUISettings({ [settingKey]: width.value });
  };

  const resetWidth = () => {
    width.value = null;
    updateUISettings({ [settingKey]: null });
  };

  useEventListener(document, 'mousemove', onResizeMove);
  useEventListener(document, 'mouseup', onResizeEnd);
  useEventListener(document, 'touchmove', onResizeMove, { passive: false });
  useEventListener(document, 'touchend', onResizeEnd);
  useEventListener(window, 'blur', onResizeEnd);

  return { panelWidth, isResizing, onResizeStart, resetWidth };
}
