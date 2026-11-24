CREATE TABLE "BoardAccount" ("username" text PRIMARY KEY, "memberId" text NOT NULL UNIQUE, "role" text NOT NULL, "passwordHash" text NOT NULL);
CREATE TABLE "BoardAccess" ("id" serial PRIMARY KEY, "actor" text NOT NULL, "username" text NOT NULL, "source" text NOT NULL, "action" text NOT NULL, "task" text, "revision" integer, "createdAt" timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP);
CREATE INDEX "BoardAccess_task_id_idx" ON "BoardAccess"("task", "id");
