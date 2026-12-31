import { Button } from "@marketplace/design-system";
import { type ChangeEvent, type ReactNode, useEffect, useRef, useState } from "react";
import { useTranslation } from "react-i18next";

const LARGEST_SIDE = 1600;

/** The parts of a request that sends one file. */
export function fileBody(file: Blob) {
  return {
    // The contract describes a file as text. The serializer sends the real file.
    body: { file: "" },
    bodySerializer: () => {
      const form = new FormData();
      form.append("file", file, "file");
      return form;
    },
  };
}

/** Photos of phones are large and can be of kinds the server does not take. This makes a JPEG of a useful size. */
export async function toJpeg(file: Blob): Promise<Blob> {
  const picture = await createImageBitmap(file);
  const scale = Math.min(1, LARGEST_SIDE / Math.max(picture.width, picture.height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(picture.width * scale);
  canvas.height = Math.round(picture.height * scale);
  canvas.getContext("2d")?.drawImage(picture, 0, 0, canvas.width, canvas.height);
  picture.close();
  return new Promise((resolve, reject) => {
    canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error("The picture cannot be read"))), "image/jpeg", 0.85);
  });
}

/** Hands a file to the browser, which puts it with the other downloads. */
export function saveFile(file: Blob, name: string) {
  const link = document.createElement("a");
  link.href = URL.createObjectURL(file);
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 60_000);
}

/** A table that Excel and similar programs open. A text never becomes a formula. */
export function tableFile(rows: (string | number)[][]) {
  const cell = (value: string | number) => {
    if (typeof value === "number") return String(value);
    return `"${(/^[=+\-@\t\r]/.test(value) ? `'${value}` : value).replaceAll('"', '""')}"`;
  };
  return new Blob([`\uFEFF${rows.map((row) => row.map(cell).join(",")).join("\r\n")}\r\n`], { type: "text/csv;charset=utf-8" });
}

/** Opens the file picker. The button carries the label, so the input itself stays hidden. */
export function FileButton({
  label,
  name,
  accept = "image/jpeg,image/png,application/pdf",
  disabled,
  onFile,
}: {
  label: string;
  /** What the file is, for people who only hear the button. */
  name: string;
  accept?: string;
  disabled?: boolean;
  onFile: (file: File) => void;
}) {
  const input = useRef<HTMLInputElement>(null);
  const change = (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    // The same file can be chosen again after an error.
    event.target.value = "";
    if (file) onFile(file);
  };
  return (
    <>
      <input ref={input} type="file" accept={accept} aria-hidden tabIndex={-1} className="hidden" onChange={change} disabled={disabled} />
      <Button variant="outline" disabled={disabled} aria-label={`${label}: ${name}`} onClick={() => input.current?.click()}>
        {label}
      </Button>
    </>
  );
}

type Load = () => Promise<{ data?: unknown }>;

/** A private file as an address that only this page can use. */
function useFile(load: Load, name: string) {
  const [file, setFile] = useState<{ url: string; type: string }>();
  const [failed, setFailed] = useState(false);
  const latest = useRef(load);
  latest.current = load;
  useEffect(() => {
    let url: string | undefined;
    let gone = false;
    setFile(undefined);
    setFailed(false);
    latest
      .current()
      .then(({ data }) => {
        if (gone || !(data instanceof Blob)) return;
        url = URL.createObjectURL(data);
        setFile({ url, type: data.type });
      })
      .catch(() => setFailed(true));
    return () => {
      gone = true;
      if (url) URL.revokeObjectURL(url);
    };
  }, [name]);
  return { file, failed };
}

/** A photo inside a page. Until it is there, and where there is none, the page shows the children. */
export function Picture({ id, load, alt, className, children }: { id: string; load: Load; alt: string; className?: string; children?: ReactNode }) {
  const { file } = useFile(load, id);
  return file ? <img src={file.url} alt={alt} className={className} /> : children;
}

/** @param id changes when another file must be loaded */
export function PrivateFile({ id, load, alt, className }: { id: string; load: Load; alt: string; className?: string }) {
  const { t } = useTranslation();
  const { file, failed } = useFile(load, id);
  let content: ReactNode = t(failed ? "fileFailed" : "loading");
  if (file?.type === "application/pdf") content = <span>PDF</span>;
  else if (file) content = <img src={file.url} alt={alt} className="size-full object-contain" />;
  return (
    <figure className="flex min-w-0 flex-col gap-2">
      <div className={`flex items-center justify-center overflow-hidden rounded-xl bg-canvas text-muted ${className ?? "h-60"}`}>{content}</div>
      {file && (
        <figcaption>
          <a href={file.url} target="_blank" rel="noreferrer" className="inline-flex min-h-11 items-center font-medium text-blue-dark underline">
            {t("fileOpen")}: {alt}
          </a>
        </figcaption>
      )}
    </figure>
  );
}
