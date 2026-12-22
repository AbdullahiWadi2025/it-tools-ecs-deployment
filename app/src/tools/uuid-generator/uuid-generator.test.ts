import { afterEach, describe, expect, it, vi } from 'vitest';
import { mount } from '@vue/test-utils';
import UuidGenerator from './uuid-generator.vue';

vi.mock('@/composable/copy', () => ({
  useCopy: () => ({ copy: vi.fn() }),
}));

describe('uuid-generator', () => {
  afterEach(() => {
    vi.restoreAllMocks();
    localStorage.clear();
  });

  it('uses crypto.getRandomValues and never Math.random when generating v1 UUIDs', async () => {
    localStorage.setItem('uuid-generator:version', 'v1');
    localStorage.setItem('uuid-generator:quantity', '1');

    const cryptoSpy = vi.spyOn(globalThis.crypto, 'getRandomValues');
    const mathRandomSpy = vi.spyOn(Math, 'random');

    const wrapper = mount(UuidGenerator, {
      global: {
        stubs: {
          'c-buttons-select': true,
          'n-input-number': true,
          'c-input-text': {
            props: ['value'],
            template: '<textarea class="uuid-value" :value="value" />',
          },
          'c-button': {
            template: '<button type="button" @click="$emit(\'click\')"><slot /></button>',
          },
        },
      },
    });

    const uuidValue = wrapper.get('textarea.uuid-value').element as HTMLTextAreaElement;
    expect(uuidValue.value).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-1[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
    expect(cryptoSpy).toHaveBeenCalled();
    expect(mathRandomSpy).not.toHaveBeenCalled();
  });
});
