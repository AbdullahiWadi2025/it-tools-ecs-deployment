import { afterEach, describe, expect, it, vi } from 'vitest';
import { createToken } from './token-generator.service';

describe('token-generator', () => {
  describe('createToken', () => {
    afterEach(() => {
      vi.restoreAllMocks();
    });
    it('should generate an empty string when all params are false', () => {
      const token = createToken({
        withLowercase: false,
        withUppercase: false,
        withNumbers: false,
        withSymbols: false,
        length: 10,
      });

      expect(token).toHaveLength(0);
    });

    it('should generate a random string with the specified length', () => {
      const createTokenWithLength = (length: number) =>
        createToken({
          withLowercase: true,
          withUppercase: true,
          withNumbers: true,
          withSymbols: true,
          length,
        });

      expect(createTokenWithLength(5)).toHaveLength(5);
      expect(createTokenWithLength(10)).toHaveLength(10);
      expect(createTokenWithLength(100)).toHaveLength(100);
    });

    it('should generate a random string with just uppercase if only withUppercase is set', () => {
      const token = createToken({
        withLowercase: false,
        withUppercase: true,
        withNumbers: false,
        withSymbols: false,
        length: 256,
      });

      expect(token).toHaveLength(256);
      expect(token).toMatch(/^[A-Z]+$/);
    });

    it('should generate a random string with just lowercase if only withLowercase is set', () => {
      const token = createToken({
        withLowercase: true,
        withUppercase: false,
        withNumbers: false,
        withSymbols: false,
        length: 256,
      });

      expect(token).toHaveLength(256);
      expect(token).toMatch(/^[a-z]+$/);
    });

    it('should generate a random string with just numbers if only withNumbers is set', () => {
      const token = createToken({
        withLowercase: false,
        withUppercase: false,
        withNumbers: true,
        withSymbols: false,
        length: 256,
      });

      expect(token).toHaveLength(256);
      expect(token).toMatch(/^[0-9]+$/);
    });

    it('should generate a random string with just symbols if only withSymbols is set', () => {
      const token = createToken({
        withLowercase: false,
        withUppercase: false,
        withNumbers: false,
        withSymbols: true,
        length: 256,
      });

      expect(token).toHaveLength(256);
      expect(token).toMatch(/^[.,;:!?./\-"'#{([-|\\@)\]=}*+]+$/);
    });

    it('should generate a random string with just letters (case incensitive) with withLowercase and withUppercase', () => {
      const token = createToken({
        withLowercase: true,
        withUppercase: true,
        withNumbers: false,
        withSymbols: false,
        length: 256,
      });

      expect(token).toHaveLength(256);
      expect(token).toMatch(/^[a-zA-Z]+$/);
    });

    it('should include N and all 26 uppercase letters A-Z', () => {
      const uppercaseAlphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
      let index = 0;
      const cryptoSpy = vi.spyOn(globalThis.crypto, 'getRandomValues').mockImplementation((array) => {
        if (array instanceof Uint32Array) {
          array[0] = index % uppercaseAlphabet.length;
          index += 1;
        }
        return array;
      });

      const token = createToken({
        withLowercase: false,
        withUppercase: true,
        withNumbers: false,
        withSymbols: false,
        length: 26,
      });

      expect(cryptoSpy).toHaveBeenCalled();
      expect(token).toBe(uppercaseAlphabet);
      expect(token).toContain('N');
      expect(new Set(token).size).toBe(26);
    });

    it('should include n and all 26 lowercase letters a-z', () => {
      const lowercaseAlphabet = 'abcdefghijklmnopqrstuvwxyz';
      let index = 0;
      const cryptoSpy = vi.spyOn(globalThis.crypto, 'getRandomValues').mockImplementation((array) => {
        if (array instanceof Uint32Array) {
          array[0] = index % lowercaseAlphabet.length;
          index += 1;
        }
        return array;
      });

      const token = createToken({
        withLowercase: true,
        withUppercase: false,
        withNumbers: false,
        withSymbols: false,
        length: 26,
      });

      expect(cryptoSpy).toHaveBeenCalled();
      expect(token).toBe(lowercaseAlphabet);
      expect(token).toContain('n');
      expect(new Set(token).size).toBe(26);
    });

    it('should use crypto.getRandomValues and never call Math.random', () => {
      const cryptoSpy = vi.spyOn(globalThis.crypto, 'getRandomValues');
      const mathRandomSpy = vi.spyOn(Math, 'random');

      const token = createToken({ length: 32 });

      expect(token).toHaveLength(32);
      expect(cryptoSpy).toHaveBeenCalled();
      expect(mathRandomSpy).not.toHaveBeenCalled();
    });

    it('should sample independently with replacement rather than shuffling repeated alphabets', () => {
      vi.spyOn(globalThis.crypto, 'getRandomValues').mockImplementation((array) => {
        if (array instanceof Uint32Array) {
          array[0] = 0;
        }
        return array;
      });

      const token = createToken({ alphabet: 'ab', length: 64 });

      expect(token).toBe('a'.repeat(64));
    });
  });
});
