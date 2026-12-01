// Shown instantly on navigation to /blog while posts load from Supabase.
export default function BlogLoading() {
  return (
    <main className="bl-page" aria-busy="true" aria-live="polite">
      <div className="container" style={{ minHeight: '60vh', display: 'grid', placeItems: 'center' }}>
        <div style={{ textAlign: 'center', opacity: 0.7 }}>
          <div className="spinner-border" role="status" aria-hidden="true" />
          <p style={{ marginTop: 12 }}>Loading articles…</p>
        </div>
      </div>
    </main>
  );
}
