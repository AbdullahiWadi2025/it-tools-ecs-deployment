import { afterEach, describe, expect, it, vi } from 'vitest';
import { mount } from '@vue/test-utils';
import DOMPurify from 'dompurify';
import MarkdownToHtml from './markdown-to-html.vue';

function mountMarkdownToHtml() {
  return mount(MarkdownToHtml, {
    global: {
      stubs: {
        'c-input-text': {
          props: ['value'],
          emits: ['update:value'],
          template: '<textarea :value="value" @input="$emit(\'update:value\', $event.target.value)" />',
        },
        'n-divider': true,
        'n-form-item': {
          template: '<div><slot /></div>',
        },
        'TextareaCopyable': {
          props: ['value'],
          template: '<pre class="html-output">{{ value }}</pre>',
        },
        'n-button': {
          template: '<button type="button" @click="$emit(\'click\')"><slot /></button>',
        },
      },
    },
  });
}

describe('markdown-to-html', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('sanitizes HTML via DOMPurify, sets opener = null, and prints without passing noopener to window.open', async () => {
    const mockPopup = {
      opener: {} as Window | null,
      document: { body: { innerHTML: '' } },
      print: vi.fn(),
    };
    const openSpy = vi.spyOn(window, 'open').mockReturnValue(mockPopup as unknown as Window);
    const sanitizeSpy = vi.spyOn(DOMPurify, 'sanitize');

    const wrapper = mountMarkdownToHtml();
    await wrapper.get('textarea').setValue('# Hello\n\n<script>alert(1)</script><img src=x onerror=alert(1)> [bad](javascript:alert(1))');
    await wrapper.get('button').trigger('click');

    expect(openSpy).toHaveBeenCalledTimes(1);
    const windowFeatures = String(openSpy.mock.calls[0]?.[2] ?? '');
    expect(windowFeatures).not.toContain('noopener');
    expect(mockPopup.opener).toBeNull();
    expect(sanitizeSpy).toHaveBeenCalledTimes(1);
    const parsed = document.createElement('div');
    parsed.innerHTML = mockPopup.document.body.innerHTML;
    expect(parsed.querySelector('h1')?.textContent).toBe('Hello');
    expect(parsed.querySelectorAll('script')).toHaveLength(0);
    expect(parsed.querySelectorAll('img')).toHaveLength(0);
    expect(parsed.querySelectorAll('[onerror]')).toHaveLength(0);
    expect(parsed.querySelectorAll('a[href^="javascript:"]')).toHaveLength(0);
    expect(mockPopup.document.body.innerHTML).not.toContain('<script');
    expect(mockPopup.document.body.innerHTML).not.toContain('<img');
    expect(mockPopup.print).toHaveBeenCalledTimes(1);
  });

  it('returns safely without throwing when window.open returns null', async () => {
    vi.spyOn(window, 'open').mockReturnValue(null);
    const sanitizeSpy = vi.spyOn(DOMPurify, 'sanitize');

    const wrapper = mountMarkdownToHtml();
    await wrapper.get('textarea').setValue('**safe**');

    await expect(wrapper.get('button').trigger('click')).resolves.toBeUndefined();
    expect(sanitizeSpy).not.toHaveBeenCalled();
  });
});
