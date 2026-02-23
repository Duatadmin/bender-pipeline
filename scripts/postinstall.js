#!/usr/bin/env node

/**
 * bender-pipeline postinstall script
 *
 * Creates a symlink from .claude/skills/bender/ to this package,
 * making the skill available as /bender in Claude Code.
 */

const fs = require("fs");
const path = require("path");

// Find the project root (walk up from node_modules)
function findProjectRoot(startDir) {
  let dir = startDir;
  while (dir !== path.dirname(dir)) {
    // We're looking for the directory that contains node_modules
    if (
      fs.existsSync(path.join(dir, "node_modules")) &&
      !dir.includes("node_modules")
    ) {
      return dir;
    }
    dir = path.dirname(dir);
  }
  return null;
}

function main() {
  const packageDir = __dirname.replace(/[/\\]scripts$/, "");
  const projectRoot = findProjectRoot(packageDir);

  if (!projectRoot) {
    console.log(
      "bender-pipeline: Could not detect project root. Skipping symlink."
    );
    console.log(
      '  To install manually: ln -s node_modules/bender-pipeline .claude/skills/bender'
    );
    return;
  }

  const skillsDir = path.join(projectRoot, ".claude", "skills");
  const symlinkPath = path.join(skillsDir, "bender");

  // Don't overwrite existing non-symlink installations
  if (fs.existsSync(symlinkPath)) {
    const stat = fs.lstatSync(symlinkPath);
    if (!stat.isSymbolicLink()) {
      console.log(
        "bender-pipeline: .claude/skills/bender/ already exists (not a symlink). Skipping."
      );
      return;
    }
    // Remove old symlink to recreate
    fs.unlinkSync(symlinkPath);
  }

  // Create .claude/skills/ if needed
  if (!fs.existsSync(skillsDir)) {
    fs.mkdirSync(skillsDir, { recursive: true });
  }

  // Create relative symlink
  const relPath = path.relative(skillsDir, packageDir);
  try {
    fs.symlinkSync(relPath, symlinkPath, "dir");
    console.log(`bender-pipeline: Skill installed at .claude/skills/bender/`);
    console.log(`  Run /bender in Claude Code to get started.`);
  } catch (err) {
    console.log(`bender-pipeline: Could not create symlink: ${err.message}`);
    console.log(
      `  To install manually: ln -s ${relPath} ${symlinkPath}`
    );
  }
}

main();
