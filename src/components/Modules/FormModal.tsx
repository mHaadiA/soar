import type { FormEvent, ReactNode } from 'react';
import { X } from 'lucide-react';

const controlClass =
  'w-full rounded-lg border border-soc-border bg-soc-surface px-3 py-2 text-sm text-soc-text placeholder:text-soc-border-light focus:border-soc-blue focus:outline-none';

interface FormModalProps {
  title: string;
  description?: string;
  submitLabel?: string;
  submitting?: boolean;
  error?: string | null;
  onClose: () => void;
  onSubmit: (event: FormEvent) => void;
  children: ReactNode;
}

/**
 * Minimal modal shell for create flows: an overlay + card with a header,
 * a scrollable body for fields, an inline error row, and Cancel/Submit.
 * Submitting disables the controls and shows a saving state.
 */
export default function FormModal({
  title,
  description,
  submitLabel = 'Create',
  submitting = false,
  error,
  onClose,
  onSubmit,
  children,
}: FormModalProps) {
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 p-4" onMouseDown={onClose}>
      <form
        className="w-full max-w-md rounded-lg border border-soc-border bg-soc-container shadow-xl"
        onMouseDown={(event) => event.stopPropagation()}
        onSubmit={onSubmit}
      >
        <div className="flex items-center justify-between border-b border-soc-border px-5 py-3">
          <div>
            <h3 className="text-sm font-semibold text-soc-text">{title}</h3>
            {description ? <p className="mt-0.5 text-xs text-soc-text-dim">{description}</p> : null}
          </div>
          <button type="button" aria-label="Close" className="text-soc-border-light transition hover:text-soc-text" onClick={onClose}>
            <X className="h-4 w-4" />
          </button>
        </div>
        <div className="max-h-[60vh] space-y-3 overflow-y-auto px-5 py-4">
          {children}
          {error ? <div className="rounded border border-soc-red/30 bg-soc-red/10 px-3 py-2 text-xs text-soc-red">{error}</div> : null}
        </div>
        <div className="flex items-center justify-end gap-2 border-t border-soc-border px-5 py-3">
          <button
            type="button"
            className="rounded-lg border border-soc-border bg-soc-surface px-3 py-1.5 text-xs font-semibold text-soc-text-dim transition hover:bg-soc-container-high hover:text-soc-text disabled:opacity-50"
            onClick={onClose}
            disabled={submitting}
          >
            Cancel
          </button>
          <button
            type="submit"
            className="rounded-lg bg-soc-blue px-3 py-1.5 text-xs font-semibold text-soc-base transition hover:opacity-90 disabled:opacity-60"
            disabled={submitting}
          >
            {submitting ? 'Saving…' : submitLabel}
          </button>
        </div>
      </form>
    </div>
  );
}

export function Field({ label, children }: { label: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="mb-1 block text-[11px] font-semibold uppercase tracking-widest text-soc-border-light">{label}</span>
      {children}
    </label>
  );
}

export function TextField({
  value,
  onChange,
  type = 'text',
  placeholder,
  required,
}: {
  value: string;
  onChange: (value: string) => void;
  type?: string;
  placeholder?: string;
  required?: boolean;
}) {
  return (
    <input
      className={controlClass}
      type={type}
      value={value}
      placeholder={placeholder}
      required={required}
      onChange={(event) => onChange(event.target.value)}
    />
  );
}

type SelectOption = string | { value: string; label: string };

export function SelectField({
  value,
  onChange,
  options,
}: {
  value: string;
  onChange: (value: string) => void;
  options: readonly SelectOption[];
}) {
  return (
    <select className={controlClass} value={value} onChange={(event) => onChange(event.target.value)}>
      {options.map((option) => {
        const opt = typeof option === 'string' ? { value: option, label: option } : option;
        return (
          <option key={opt.value} value={opt.value}>
            {opt.label}
          </option>
        );
      })}
    </select>
  );
}

export function CheckboxField({
  label,
  checked,
  onChange,
}: {
  label: string;
  checked: boolean;
  onChange: (checked: boolean) => void;
}) {
  return (
    <label className="flex items-center gap-2">
      <input
        type="checkbox"
        className="h-4 w-4 rounded border-soc-border bg-soc-surface text-soc-blue focus:ring-0"
        checked={checked}
        onChange={(event) => onChange(event.target.checked)}
      />
      <span className="text-sm text-soc-text">{label}</span>
    </label>
  );
}
