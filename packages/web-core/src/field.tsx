import { cn, inputStyle } from "@marketplace/design-system";
import { type ComponentProps, type ReactNode, useId } from "react";

interface FieldProps extends Omit<ComponentProps<"input">, "children" | "prefix"> {
  label: string;
  error?: string | undefined;
  /** Shown in front of the input, for example +94. */
  prefix?: string;
  /** In place of the plain input, for example a select. */
  children?: (props: { id: string; className: string }) => ReactNode;
}

export function Field({ label, error, prefix, children, className, ...input }: FieldProps) {
  const id = useId();
  const style = cn(inputStyle, error && "border-danger", className);
  return (
    <div className="flex flex-col gap-1.5">
      <label htmlFor={id} className="text-sm font-semibold">
        {label}
      </label>
      {children ? (
        children({ id, className: style })
      ) : (
        <div className="flex items-center gap-2">
          {prefix && <span className="font-semibold">{prefix}</span>}
          <input id={id} aria-invalid={error !== undefined} aria-describedby={error ? `${id}-error` : undefined} className={style} {...input} />
        </div>
      )}
      {error && (
        <span id={`${id}-error`} role="alert" className="text-sm text-danger">
          {error}
        </span>
      )}
    </div>
  );
}
