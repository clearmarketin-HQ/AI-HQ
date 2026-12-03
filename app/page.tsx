import { Shell } from "@/components/Shell";
import { TopRail } from "@/components/TopRail";
import { DashboardGrid } from "@/components/dashboard/DashboardGrid";
import { CaptureBox } from "@/components/dashboard/CaptureBox";
import { Operators } from "@/components/dashboard/Operators";
import { FinancePulse } from "@/components/dashboard/FinancePulse";
import { KeyBlockers } from "@/components/dashboard/KeyBlockers";
import { Session } from "@/components/dashboard/Session";
import { Pipeline } from "@/components/dashboard/Pipeline";
import { Priorities } from "@/components/dashboard/Priorities";
import { Calendar } from "@/components/dashboard/Calendar";
import { MarketingPulse } from "@/components/dashboard/MarketingPulse";
import { parseOrgParam } from "@/lib/data/org-filter";

export default async function Home({
  searchParams,
}: {
  searchParams: Promise<{ org?: string | string[] }>;
}) {
  const filter = parseOrgParam((await searchParams).org);

  return (
    <Shell>
      <TopRail />
      <DashboardGrid
        left={
          <>
            <Operators />
            <FinancePulse />
            <KeyBlockers />
          </>
        }
        center={
          <>
            <Session />
            <Pipeline />
            <Priorities filter={filter} />
          </>
        }
        right={
          <>
            <Calendar />
            <MarketingPulse />
          </>
        }
      />
      <CaptureBox />
    </Shell>
  );
}
