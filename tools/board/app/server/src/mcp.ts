import type { Identity } from './accounts.js';
import { history, recordRead } from './history.js';
import { storyDefaults } from './story.js';
import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import type { FastifyInstance } from 'fastify';
import type { PrismaClient } from '@prisma/client';
import { z } from 'zod';
import {
  blockers,
  dependentTasks,
  reviewerFor,
  statusLabel,
  type Board,
  type Change,
  type Item,
} from './board.js';
import { readBoard, writeBoard } from './persistence.js';

function summary(board: Board, task: Item) {
  return {
    ...task,
    character: task.character || storyDefaults[task.group]?.character,
    moment: task.moment || storyDefaults[task.group]?.moment,
    gate: task.gate || storyDefaults[task.group]?.gate,
    reviewer: reviewerFor(task),
    progress: task.stage === 'done' ? 100 : task.progress || 0,
    status: statusLabel(board, task),
    waitingFor: blockers(board, task),
    successors: dependentTasks(board, task.id).map((t) => t.id),
  };
}
function result(value: unknown) {
  return { content: [{ type: 'text' as const, text: JSON.stringify(value) }] };
}
function toolsFor(prisma: PrismaClient, who: Identity) {
  const actor = who.memberId;
  const server = new McpServer(
    { name: 'qingshan-board', version: '0.4.2' },
    {
      instructions:
        '团队成员自由发布与认领任务，仅通过前置依赖关系（deps）组织开发顺序。若已知本人 GitHub 账号，可调用 update_profile 同步昵称与头像。提交 PR 后调用 update_progress 回写实际百分比和 PR URL，随后由负责人调用 set_task_status 将 stage 设为 done，进度自动变为 100%。',
    },
  );
  const version = {
    revision: z.number().int().nonnegative().describe('list_tasks 或 get_task 返回的看板版本'),
    requestId: z.string().uuid().describe('为此次操作生成 UUID；重试时沿用同一编号'),
  };
  async function write(revision: number, id: string, command: Change['command']) {
    const board = await writeBoard(prisma, { id, revision, actor, command }, 'mcp', who.username);
    return result({ revision: board.revision, entry: board.log.find((e) => e.id === id) });
  }
  server.registerTool(
    'list_tasks',
    {
      description: '读取全部任务、成员、依赖关系和当前版本。',
      inputSchema: {
        owner: z.string().optional(),
        mineToClaim: z.boolean().optional().describe('仅当前可认领开工的任务'),
      },
      annotations: { readOnlyHint: true },
    },
    async ({ owner, mineToClaim }) => {
      const board = await readBoard(prisma);
      await recordRead(prisma, who, 'mcp', 'list_tasks', board.revision);
      return result({
        revision: board.revision,
        actor,
        profileHint: '若已确认本人的 GitHub 身份，用 update_profile 同步昵称和头像。登录账号不变。',
        members: board.members,
        groups: board.groups,
        tasks: board.tasks
          .filter(
            (t) =>
              (owner === undefined || t.owner === owner) &&
              (!mineToClaim ||
                ((t.stage === 'todo' || (t.stage === 'doing' && !t.owner)) &&
                  (!t.owner || t.owner === actor) &&
                  !blockers(board, t).length)),
          )
          .map((t) => summary(board, t)),
      });
    },
  );
  server.registerTool(
    'get_task',
    {
      description: '读取任务、前置、后续及该任务的工作记录。',
      inputSchema: { task: z.string() },
      annotations: { readOnlyHint: true },
    },
    async ({ task }) => {
      const board = await readBoard(prisma),
        item = board.tasks.find((t) => t.id === task);
      await recordRead(prisma, who, 'mcp', 'get_task', board.revision, task);
      if (!item) throw new Error('任务不存在');
      return result({
        revision: board.revision,
        task: summary(board, item),
        log: board.log.filter((e) => e.task === task),
      });
    },
  );
  server.registerTool(
    'save_task',
    {
      description: '新建或编辑子任务。编辑时先读取任务，保留未修改的字段。',
      inputSchema: {
        ...version,
        task: z.string().optional().describe('编辑时指定已有任务 ID；新建时省略'),
        character: z.string().optional(),
        moment: z.string().optional(),
        gate: z.string().optional(),
        days: z.number().int().min(1).max(60).optional(),
        title: z.string().min(1).max(120),
        group: z.string().optional().describe('兼容已有工作项，创建公开任务时可省略'),
        owner: z.string().optional().describe('成员 ID；新任务默认公开待认领'),
        description: z.string().max(4000),
        deps: z.array(z.string()).describe('全部前置任务 ID'),
      },
    },
    async ({ requestId, revision, task, group, owner, ...fields }) => {
      const board = await readBoard(prisma);
      const previous = task ? board.tasks.find((item) => item.id === task) : undefined;
      return write(revision, requestId, {
        kind: task ? 'edit' : 'create',
        task: task || 'task-' + requestId,
        fields: {
          ...fields,
          group: group ?? previous?.group ?? board.groups[0]?.id ?? '',
          owner: owner ?? previous?.owner ?? '',
        },
      });
    },
  );
  server.registerTool(
    'set_task_status',
    {
      description: '负责人将进行中的任务直接设为 done；完成后进度为 100%，解锁后续任务。',
      inputSchema: {
        ...version,
        task: z.string(),
        stage: z.enum(['todo', 'doing', 'review', 'done']).describe('认领后使用 done 完成；review 仅兼容旧客户端的完成请求'),
        comment: z.string().max(1000).optional(),
      },
    },
    ({ requestId, revision, task, stage, comment }) =>
      write(revision, requestId, { kind: 'stage', task, stage, comment }),
  );
  server.registerTool(
    'add_work_note',
    {
      description: '在子任务下追加开发记录、提交号或协调事项。',
      inputSchema: {
        ...version,
        task: z.string(),
        text: z.string().trim().min(1).max(4000),
      },
    },
    ({ requestId, revision, task, text }) => write(revision, requestId, { kind: 'note', task, text }),
  );
  server.registerTool(
    'claim_task',
    {
      description: '以登录成员身份认领并开工，校验前置和任务版本',
      inputSchema: { ...version, task: z.string() },
    },
    ({ revision, requestId, task }) => write(revision, requestId, { kind: 'claim', task }),
  );
  server.registerTool(
    'delete_task',
    {
      description: '删除没有后续依赖的任务，保留历史和删除前快照',
      inputSchema: { ...version, task: z.string() },
      annotations: { destructiveHint: true },
    },
    ({ revision, requestId, task }) => write(revision, requestId, { kind: 'delete', task }),
  );
  server.registerTool(
    'list_history',
    {
      description:
        '分页查询成员、来源、版本和变更前后快照。已删除任务亦可按原 ID 检索。kind=read 查询访问记录',
      inputSchema: {
        task: z.string().optional(),
        kind: z.enum(['change', 'read']).optional(),
        before: z.number().int().positive().optional(),
        limit: z.number().int().min(1).max(100).optional(),
      },
      annotations: { readOnlyHint: true },
    },
    async (input) => {
      const board = await readBoard(prisma);
      const output = await history(prisma, board, input);
      await recordRead(prisma, who, 'mcp', 'list_history', board.revision, input.task);
      return result(output);
    },
  );
  server.registerTool(
    'update_progress',
    {
      description: '负责人记录 0–99% 的实际开发进度，可附 PR 地址及验证说明。完成时自动记为 100%',
      inputSchema: {
        ...version,
        task: z.string(),
        value: z.number().int().min(0).max(99),
        pr: z.string().optional(),
        note: z.string().optional(),
      },
    },
    ({ requestId, revision, ...change }) => write(revision, requestId, { kind: 'progress', ...change }),
  );
  server.registerTool(
    'update_profile',
    {
      description:
        '仅更新当前登录成员的显示昵称和头像。已知且确认 GitHub 身份时使用其 name 或 login、avatar_url；不可猜测账号。',
      inputSchema: { ...version, name: z.string().optional(), avatar: z.string().optional() },
    },
    ({ requestId, revision, ...fields }) => write(revision, requestId, { kind: 'profile', ...fields }),
  );
  return server;
}
export function registerMcp(app: FastifyInstance, prisma: PrismaClient) {
  app.post('/mcp', async (request, reply) => {
    const server = toolsFor(prisma, request.identity!);
    const transport = new StreamableHTTPServerTransport({
      sessionIdGenerator: undefined,
      enableJsonResponse: true,
    });
    await server.connect(transport);
    reply.hijack();
    reply.raw.once('close', () => {
      void server.close();
    });
    await transport.handleRequest(request.raw, reply.raw, request.body);
  });
  // Stateless HTTP clients may probe for an optional standalone event stream.
  app.get('/mcp', async (_request, reply) => reply.code(405).header('Allow', 'POST').send());
}
