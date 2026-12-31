import { api, Waiting } from "@marketplace/web-core";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { Navigate, useNavigate, useParams } from "react-router";
import { CancelQuestion } from "../refunds";
import { useCarBooking } from "./use-rides";

/** Shows what comes back before paid seats in a shared car are given up. */
export function CarCancelPage() {
  const { id = "" } = useParams();
  const queries = useQueryClient();
  const navigate = useNavigate();
  const { data: booking, error, isFetching, refetch } = useCarBooking(id);
  const cancel = useMutation({
    mutationFn: (refund: number) => api.POST("/api/v1/car-sharing/bookings/{id}/cancel", { params: { path: { id } }, body: { refund } }),
    onSuccess: () => navigate(`/car-bookings/${id}`, { replace: true }),
    onSettled: () => Promise.all([["car-bookings"], ["car-offer"], ["refunds", id]].map((queryKey) => queries.invalidateQueries({ queryKey }))),
  });
  if (!booking) return <Waiting error={isFetching ? undefined : error} retry={refetch} />;
  const terms = booking.cancellation;
  if (!terms) return <Navigate to={`/car-bookings/${id}`} replace />;
  return <CancelQuestion booking={booking} terms={terms} error={cancel.error} busy={cancel.isPending} back={`/car-bookings/${id}`} onSure={() => cancel.mutate(terms.refund)} />;
}
