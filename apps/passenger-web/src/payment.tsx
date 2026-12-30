import type { components } from "@marketplace/api-client";
import { Button, Panel } from "@marketplace/design-system";
import { api } from "@marketplace/web-core";
import { useMutation } from "@tanstack/react-query";
import { useTranslation } from "react-i18next";

/** Starting an online payment, and ending it by hand while only the test payment exists. */
export function usePayment(input: components["schemas"]["PaymentInput"], fresh: () => Promise<unknown>) {
  const start = useMutation({
    mutationFn: async () => (await api.POST("/api/v1/payments/initialize", { body: input })).data,
    onSuccess: (payment) => {
      if (payment?.checkoutUrl) window.location.assign(payment.checkoutUrl);
    },
  });
  const finish = useMutation({
    mutationFn: async ({ payment, paid }: { payment: string; paid: boolean }) =>
      (await api.POST("/api/v1/payments/{id}/test-result", { params: { path: { id: payment } }, body: { paid } })).data,
    onSuccess: async () => {
      start.reset();
      await fresh();
    },
  });
  return { start, finish };
}

export function TestPayment({ id, finish }: { id: string; finish: ReturnType<typeof usePayment>["finish"] }) {
  const { t } = useTranslation();
  return (
    <Panel title={t("payTestTitle")}>
      <p>{t("payTestHelp")}</p>
      <div className="flex flex-wrap gap-3">
        <Button disabled={finish.isPending} onClick={() => finish.mutate({ payment: id, paid: true })}>
          {t("payTestGood")}
        </Button>
        <Button variant="outline" disabled={finish.isPending} onClick={() => finish.mutate({ payment: id, paid: false })}>
          {t("payTestBad")}
        </Button>
      </div>
    </Panel>
  );
}
