export default function AppsLoading() {
  return (
    <div
      aria-busy="true"
      aria-label="Loading module workspace"
      className="animate-pulse space-y-4"
    >
      {/* Row-height-locked Odoo 19 ControlPanel skeleton (61px) */}
      <div className="flex min-h-[61px] flex-wrap items-center justify-between gap-3 border-b border-[#dee2e6] bg-[#f8f9fa] px-4 py-2">
        <div className="flex items-center gap-3">
          <div className="h-[33px] w-24 rounded-md bg-[#dee2e6]" />
          <div className="h-5 w-44 rounded bg-[#e7ebed]" />
        </div>
        <div className="h-[37px] w-full max-w-md rounded-full border border-[#dee2e6] bg-white" />
        <div className="flex items-center gap-2">
          <div className="h-5 w-16 rounded bg-[#e7ebed]" />
          <div className="h-[27px] w-[96px] rounded border border-[#dee2e6] bg-white" />
        </div>
      </div>

      {/* Row-height-locked Odoo 19 DataTable skeleton (40px header + 40px rows + 37.5px footer) */}
      <div className="overflow-hidden rounded-lg border border-[#dee2e6] bg-white">
        <div className="flex h-[40px] items-center gap-4 border-b border-[#dee2e6] bg-[#f8f9fa] px-3">
          <div className="h-3 w-24 rounded bg-[#dee2e6]" />
          <div className="h-3 w-36 rounded bg-[#dee2e6]" />
          <div className="h-3 w-20 rounded bg-[#dee2e6]" />
          <div className="ml-auto h-3 w-28 rounded bg-[#dee2e6]" />
        </div>
        <div className="divide-y divide-[#dee2e6]">
          {[0, 1, 2, 3, 4, 5, 6].map((row) => (
            <div key={row} className="flex h-[40px] items-center gap-4 px-3">
              <div className="h-3.5 w-24 rounded bg-[#f1f5f9]" />
              <div className="h-3.5 w-48 rounded bg-[#f1f5f9]" />
              <div className="h-5 w-20 rounded-full bg-[#e7ebed]" />
              <div className="ml-auto h-3.5 w-24 rounded bg-[#f1f5f9]" />
            </div>
          ))}
        </div>
        <div className="flex h-[37.5px] items-center justify-end gap-3 border-t border-[#dee2e6] bg-[#e7ebed] px-3">
          <div className="h-4 w-32 rounded bg-[#dee2e6]" />
          <div className="h-4 w-28 rounded bg-[#dee2e6]" />
        </div>
      </div>
    </div>
  );
}
