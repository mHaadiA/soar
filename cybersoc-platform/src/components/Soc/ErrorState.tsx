export default function ErrorState({ message }: { message: string }) {
  return (
    <div className="rounded-3xl border border-rose-400/30 bg-rose-500/10 p-6 text-rose-100">
      <div className="text-lg font-semibold">Data unavailable</div>
      <div className="mt-2 text-sm">{message}</div>
    </div>
  );
}
