import { Hono } from "hono";
import { getSupabase } from "../lib/supabase";

const b2bRouter = new Hono();

// ─── Types ──────────────────────────────────────────────────────────────────

interface B2BLead {
  id: string;
  structure: string;
  name: string;
  email: string;
  phone?: string;
  residents?: string;
  message?: string;
  created_at: string;
  status: "new" | "contacted" | "demo_scheduled" | "converted" | "lost";
}

// In-memory fallback when Supabase is not configured
const memoryLeads = new Map<string, B2BLead>();

// ─── Storage Helpers ────────────────────────────────────────────────────────

async function createLead(lead: B2BLead): Promise<B2BLead> {
  const supabase = getSupabase();
  if (supabase) {
    const { data, error } = await supabase
      .from("b2b_leads")
      .insert(lead)
      .select()
      .single();
    if (error) throw new Error(`Supabase insert error: ${error.message}`);
    return data as B2BLead;
  }
  memoryLeads.set(lead.id, lead);
  return lead;
}

async function getAllLeads(): Promise<B2BLead[]> {
  const supabase = getSupabase();
  if (supabase) {
    const { data, error } = await supabase
      .from("b2b_leads")
      .select("*")
      .order("created_at", { ascending: false });
    if (error) throw new Error(`Supabase select error: ${error.message}`);
    return (data || []) as B2BLead[];
  }
  return Array.from(memoryLeads.values()).sort(
    (a, b) =>
      new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
  );
}

async function getLeadById(id: string): Promise<B2BLead | null> {
  const supabase = getSupabase();
  if (supabase) {
    const { data, error } = await supabase
      .from("b2b_leads")
      .select("*")
      .eq("id", id)
      .single();
    if (error) return null;
    return data as B2BLead;
  }
  return memoryLeads.get(id) || null;
}

async function updateLeadStatus(
  id: string,
  status: B2BLead["status"]
): Promise<B2BLead | null> {
  const supabase = getSupabase();
  if (supabase) {
    const { data, error } = await supabase
      .from("b2b_leads")
      .update({ status })
      .eq("id", id)
      .select()
      .single();
    if (error) return null;
    return data as B2BLead;
  }
  const lead = memoryLeads.get(id);
  if (!lead) return null;
  lead.status = status;
  memoryLeads.set(id, lead);
  return lead;
}

// ─── Routes ─────────────────────────────────────────────────────────────────

/**
 * POST /api/b2b/contact
 * Submit a contact request for MonAdmin Pro
 */
b2bRouter.post("/contact", async (c) => {
  try {
    // Reject oversized payloads before parsing (abuse/DoS guard).
    if (Number(c.req.header("content-length") ?? 0) > 64 * 1024) {
      return c.json({ error: "Payload too large" }, 413);
    }

    const body = await c.req.json();
    const { structure, name, email, phone, residents, message } = body;

    if (!structure || !name || !email) {
      return c.json({ error: "structure, name, and email are required" }, 400);
    }

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
      return c.json({ error: "Invalid email format" }, 400);
    }

    // Bound each field to prevent storage abuse and oversized stored content.
    const limits: Record<string, number> = {
      structure: 200, name: 200, email: 320, phone: 40, residents: 40, message: 5000,
    };
    for (const [field, value] of Object.entries({ structure, name, email, phone, residents, message })) {
      const max = limits[field];
      if (max !== undefined && typeof value === "string" && value.length > max) {
        return c.json({ error: `Field '${field}' exceeds ${max} characters` }, 400);
      }
    }

    const id = `lead_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;

    const lead = await createLead({
      id,
      structure,
      name,
      email,
      phone,
      residents,
      message,
      created_at: new Date().toISOString(),
      status: "new",
    });

    // Do not log PII (name/email/phone) — log identifiers only.
    console.log(`[B2B] New lead received:`, { id: lead.id });

    return c.json({
      success: true,
      message:
        "Votre demande a été envoyée. Notre équipe vous contactera sous 24h.",
      leadId: lead.id,
    });
  } catch (error) {
    console.error("[B2B] Error processing contact:", error);
    return c.json({ error: "Failed to process contact request" }, 500);
  }
});

/**
 * GET /api/b2b/leads
 * Get all leads (admin endpoint)
 */
b2bRouter.get("/leads", async (c) => {
  try {
    const allLeads = await getAllLeads();
    return c.json({
      success: true,
      count: allLeads.length,
      leads: allLeads,
    });
  } catch (error) {
    console.error("[B2B] Error fetching leads:", error);
    return c.json({ error: "Failed to fetch leads" }, 500);
  }
});

/**
 * PATCH /api/b2b/leads/:id
 * Update lead status (admin endpoint)
 */
b2bRouter.patch("/leads/:id", async (c) => {
  try {
    const id = c.req.param("id");
    const body = await c.req.json();
    const { status } = body;

    const validStatuses = [
      "new",
      "contacted",
      "demo_scheduled",
      "converted",
      "lost",
    ];
    if (!status || !validStatuses.includes(status)) {
      return c.json({ error: "A valid 'status' is required" }, 400);
    }

    const lead = await updateLeadStatus(id, status);
    if (!lead) {
      return c.json({ error: "Lead not found" }, 404);
    }

    return c.json({ success: true, lead });
  } catch (error) {
    console.error("[B2B] Error updating lead:", error);
    return c.json({ error: "Failed to update lead" }, 500);
  }
});

/**
 * GET /api/b2b/pricing
 * Get current pricing plans
 */
b2bRouter.get("/pricing", async (c) => {
  const plans = [
    {
      id: "starter",
      name: "Starter",
      price: 79,
      currency: "EUR",
      interval: "month",
      maxResidents: 20,
      features: [
        "Scan illimité de courriers",
        "Analyse IA des documents",
        "Alertes échéances",
        "Support email",
        "2 comptes gestionnaires",
      ],
    },
    {
      id: "pro",
      name: "Pro",
      price: 149,
      currency: "EUR",
      interval: "month",
      maxResidents: 50,
      features: [
        "Tout Starter +",
        "Dashboard multi-résidents",
        "Notifications familles",
        "Export rapports PDF",
        "5 comptes gestionnaires",
        "Support prioritaire",
      ],
      popular: true,
    },
    {
      id: "enterprise",
      name: "Enterprise",
      price: 299,
      currency: "EUR",
      interval: "month",
      maxResidents: -1,
      features: [
        "Tout Pro +",
        "Multi-établissements",
        "API & intégrations",
        "Formation sur site",
        "Gestionnaires illimités",
        "Account manager dédié",
        "SLA garanti 99.9%",
      ],
    },
  ];

  return c.json({
    success: true,
    plans,
    customPricing: {
      available: true,
      minResidents: 150,
      contactEmail: "pro@monadmin.fr",
    },
  });
});

export { b2bRouter };
