import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "../lib/api";
import { fullDate } from "../lib/format";
import { Card, Empty, Spinner } from "../components/ui";

type Person = { id: string; name: string; email: string; role: string; status: string };

type Report = {
  id: string;
  reason: string;
  details: string | null;
  context: string;
  status: "OPEN" | "ACTIONED" | "DISMISSED";
  createdAt: string;
  reporter: Person;
  target: Person;
};

export function Reports() {
  const qc = useQueryClient();
  const log = useQuery({
    queryKey: ["reports"],
    queryFn: () => api<Report[]>("/admin/reports"),
    refetchInterval: 30_000,
  });
  const close = useMutation({
    mutationFn: ({ id, status }: { id: string; status: "ACTIONED" | "DISMISSED" }) =>
      api(`/admin/reports/${id}`, { method: "POST", body: { status } }),
    onSettled: () => qc.invalidateQueries({ queryKey: ["reports"] }),
  });

  const rows = log.data ?? [];

  return (
    <>
      <h1>Reports</h1>
      <p className="muted" style={{ marginTop: 4, marginBottom: 18 }}>
        Listings and chats that users have flagged. Review within a day: suspend or block the account under
        Accounts, then mark the report actioned.
      </p>
      <Card padded={false}>
        {log.isLoading ? (
          <Spinner />
        ) : log.isError ? (
          <Empty>Couldn’t load reports.</Empty>
        ) : rows.length === 0 ? (
          <Empty>No reports yet.</Empty>
        ) : (
          <table>
            <thead>
              <tr>
                <th>When</th>
                <th>Reported</th>
                <th>Why</th>
                <th>What was reported</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((row) => (
                <tr key={row.id}>
                  <td className="muted">{fullDate(row.createdAt)}</td>
                  <td>
                    {row.target.name}
                    <span className="sub">{row.target.email}</span>
                    <span className="sub">by {row.reporter.email}</span>
                  </td>
                  <td>
                    {row.reason}
                    {row.details ? <span className="sub">{row.details}</span> : null}
                  </td>
                  <td style={{ whiteSpace: "pre-wrap" }}>{row.context}</td>
                  <td>
                    {row.status === "OPEN" ? (
                      <>
                        <button disabled={close.isPending} onClick={() => close.mutate({ id: row.id, status: "ACTIONED" })}>
                          Actioned
                        </button>{" "}
                        <button disabled={close.isPending} onClick={() => close.mutate({ id: row.id, status: "DISMISSED" })}>
                          Dismiss
                        </button>
                      </>
                    ) : (
                      row.status
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Card>
    </>
  );
}
