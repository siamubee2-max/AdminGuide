import { z } from "zod";

/**
 * Environment variable schema using Zod
 * This ensures all required environment variables are present and valid
 */
const envSchema = z
  .object({
    // Server Configuration
    PORT: z.string().optional().default("3000"),
    NODE_ENV: z.string().optional(),
    BACKEND_URL: z.url("BACKEND_URL must be a valid URL").default("http://localhost:3000"), // Public URL of this backend; set per host (Railway/Render/VPS)

    // Security-critical secrets (validated so a missing one is loud, not silent).
    ADMIN_API_KEY: z.string().min(16).optional(),
    APP_API_KEY: z.string().min(16).optional(),
  })
  .superRefine((env, ctx) => {
    // In production the auth gates MUST be configured — otherwise admin and
    // AI endpoints silently change behavior. Fail loudly at startup instead.
    if (env.NODE_ENV === "production") {
      for (const key of ["ADMIN_API_KEY", "APP_API_KEY"] as const) {
        if (!env[key]) {
          ctx.addIssue({
            code: "custom",
            path: [key],
            message: `${key} is required in production (min 16 chars)`,
          });
        }
      }
    }
  });

/**
 * Validate and parse environment variables
 */
function validateEnv() {
  try {
    const parsed = envSchema.parse(process.env);
    console.log("✅ Environment variables validated successfully");
    return parsed;
  } catch (error) {
    if (error instanceof z.ZodError) {
      console.error("❌ Environment variable validation failed:");
      error.issues.forEach((err: any) => {
        console.error(`  - ${err.path.join(".")}: ${err.message}`);
      });
      console.error("\nPlease check your .env file and ensure all required variables are set.");
      process.exit(1);
    }
    throw error;
  }
}

/**
 * Validated and typed environment variables
 */
export const env = validateEnv();

/**
 * Type of the validated environment variables
 */
export type Env = z.infer<typeof envSchema>;

/**
 * Extend process.env with our environment variables
 */
declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace NodeJS {
    // eslint-disable-next-line import/namespace
    interface ProcessEnv extends z.infer<typeof envSchema> {}
  }
}
