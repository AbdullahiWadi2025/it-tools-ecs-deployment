import { ref } from 'vue';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { getMimeTypeFromBase64, getMimeTypeFromExtension, useDownloadFileFromBase64 } from './downloadBase64';

describe('downloadBase64', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  describe('getMimeTypeFromBase64', () => {
    it('when the base64 string has a data URI, it returns the mime type', () => {
      expect(getMimeTypeFromBase64({ base64String: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAUA' })).to.deep.equal({ mimeType: 'image/png' });
      expect(getMimeTypeFromBase64({ base64String: 'data:image/jpg;base64,iVBORw0KGgoAAAANSUhEUgAAAAUA' })).to.deep.equal({ mimeType: 'image/jpg' });
    });

    it('when the base64 string has no data URI, it try to infer the mime type from the signature', () => {
      // https://en.wikipedia.org/wiki/List_of_file_signatures

      // PNG
      expect(getMimeTypeFromBase64({ base64String: 'iVBORw0KGgoAAAANSUhEUgAAAAUA' })).to.deep.equal({ mimeType: 'image/png' });

      // GIF
      expect(getMimeTypeFromBase64({ base64String: 'R0lGODdh' })).to.deep.equal({ mimeType: 'image/gif' });
      expect(getMimeTypeFromBase64({ base64String: 'R0lGODlh' })).to.deep.equal({ mimeType: 'image/gif' });

      // JPG
      expect(getMimeTypeFromBase64({ base64String: '/9j/' })).to.deep.equal({ mimeType: 'image/jpg' });

      // PDF
      expect(getMimeTypeFromBase64({ base64String: 'JVBERi0' })).to.deep.equal({ mimeType: 'application/pdf' });
    });

    it('when the base64 string has no data URI and no signature, it returns an undefined mimeType', () => {
      expect(getMimeTypeFromBase64({ base64String: 'JVBERi' })).to.deep.equal({ mimeType: undefined });
    });
  });

  describe('getMimeTypeFromExtension', () => {
    it('returns the MIME type for known extensions and false for unknown ones', () => {
      expect(getMimeTypeFromExtension('txt')).toBe('text/plain');
      expect(getMimeTypeFromExtension('png')).toBe('image/png');
      expect(getMimeTypeFromExtension('pdf')).toBe('application/pdf');
      expect(getMimeTypeFromExtension('unknownext123')).toBe(false);
    });
  });

  describe('useDownloadFileFromBase64', () => {
    it('builds a valid data URI using lookup and never emits data:false;base64,', () => {
      const clickSpy = vi.fn();
      const anchor = { href: '', download: '', click: clickSpy } as unknown as HTMLAnchorElement;
      const createElementSpy = vi.spyOn(document, 'createElement').mockReturnValue(anchor);

      useDownloadFileFromBase64({
        source: ref('aGVsbG8='),
        filename: 'note',
        extension: 'txt',
      }).download();

      expect(createElementSpy).toHaveBeenCalledWith('a');
      expect(anchor.href).toBe('data:text/plain;base64,aGVsbG8=');
      expect(anchor.href).not.toContain('data:false;base64,');
      expect(anchor.download).toBe('note.txt');
      expect(clickSpy).toHaveBeenCalledTimes(1);
    });

    it('falls back to application/octet-stream for unknown extensions', () => {
      const clickSpy = vi.fn();
      const anchor = { href: '', download: '', click: clickSpy } as unknown as HTMLAnchorElement;
      vi.spyOn(document, 'createElement').mockReturnValue(anchor);

      useDownloadFileFromBase64({
        source: ref('aGVsbG8='),
        filename: 'payload',
        extension: 'unknownext123',
      }).download();

      expect(anchor.href).toBe('data:application/octet-stream;base64,aGVsbG8=');
      expect(anchor.href).not.toContain('data:false;base64,');
      expect(anchor.download).toBe('payload.unknownext123');
      expect(clickSpy).toHaveBeenCalledTimes(1);
    });
  });
});
