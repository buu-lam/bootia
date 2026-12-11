// Généré par templates/pipeline/gen-harness.py : ne pas modifier à la main.
// Refuse les commandes shell destructrices en réutilisant .opencode/hooks/block-dangerous.sh (sortie 2 = refus).
export const Bootia = async ({ $, worktree, directory }) => {
  const root = worktree || directory;
  return {
    "tool.execute.before": async (input, output) => {
      if (input.tool !== "bash") return;
      const payload = JSON.stringify({ tool_name: "Bash", tool_input: { command: String(output.args?.command ?? "") } });
      const res = await $`bash ${root + "/.opencode/hooks/block-dangerous.sh"} < ${new Response(payload)}`.nothrow().quiet();
      if (res.exitCode === 2) {
        throw new Error(res.stderr.toString().trim() || "Commande bloquée par block-dangerous.sh");
      }
    },
  };
};
