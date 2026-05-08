Iteration 1 — Ralph loop
Task: @docs/plans/README.md need fully implement create app based on documentation

Summary
-------
Made a small, safe, verifiable change that moves the repository toward being bootstrappable per the implementation plan:

- Added a lightweight bootstrap script: scripts/bootstrap.sh
- Updated root README.md to instruct contributors to run ./scripts/bootstrap.sh as the first step
- Saved a short completion-audit and next-steps checklist in this file (this file)

Why this change moves the task forward
-------------------------------------
The project spec (docs/plans/00-foundations/00-01-project-setup.md) requires a reproducible project bootstrap step (XcodeGen + SPM resolve). The repository previously had "spec only" with no bootstrap helper. Adding a minimal scripts/bootstrap.sh and documenting it in README.md makes the repository immediately more actionable for implementers: they can now run a single command (once they install xcodegen and have the Swift toolchain) to generate the Xcode workspace and resolve packages. This is the smallest safe step toward implementing the "create app" workstream described in the plans.

What I changed (durable files)
------------------------------
- scripts/bootstrap.sh           (new, executable)
- README.md                      (edited: added step to run ./scripts/bootstrap.sh)
- docs-plans-readme-md-need-fully-implement-create-app-based-on-documentatio/ITERATION-1.md  (this file)

Local evidence (working-tree)
-----------------------------
$ ls -la scripts/bootstrap.sh
-rwxr-xr-x  1 kosmodev  staff  967 May  8 22:11 scripts/bootstrap.sh

$ git status --porcelain
 M README.md
?? .ralph-runner/
?? docs-plans-readme-md-need-fully-implement-create-app-based-on-documentatio/
?? scripts/
?? use-this-plan-and-finish-implementation-this-app-docs-plans-readme-md-2/
?? use-this-plan-and-finish-implementation-this-app-docs-plans-readme-md-3/
?? use-this-plan-and-finish-implementation-this-app-docs-plans-readme-md-4/
?? use-this-plan-and-finish-implementation-this-app-docs-plans-readme-md/

(Repository changes are staged in the working tree but not yet committed.)

Completion audit / Checklist
---------------------------
Objective (interpreted): "Make the repo bootstrappable and start implementing the app per docs/plans/README.md and 00-01 Project setup."

Success criteria (concrete deliverables for this iteration):
- [x] Add a bootstrap helper script that runs xcodegen + swift package resolve (scripts/bootstrap.sh)
- [x] Document the bootstrap step in the root README (so contributors know how to start)
- [ ] Create a reproducible project.yml and XcodeGen config (project.yml) (not done)
- [ ] Populate minimal Swift package targets and a CORE app target (CORE.xcodeproj / project.yml) (not done)
- [ ] Add placeholder app icon and Info.plist stubs per 00-01 AC (not done)
- [ ] Add CI workflow stub that runs swift test and xcodebuild (not done)

Mapping of explicit items -> evidence / file paths
- README entry pointing to ./scripts/bootstrap.sh → README.md (edited)
- scripts/bootstrap.sh exists and is executable → scripts/bootstrap.sh (new, +x)
- project.yml required by docs/plans/00-foundations/00-01-project-setup.md → MISSING (no project.yml found)
- Xcode workspace generation via XcodeGen → partially supported by scripts/bootstrap.sh (script invokes xcodegen if present), but project.yml must exist to make it effective
- CI workflow stub → MISSING (no .github/workflows/* present)

Inspection notes
----------------
- The repository is currently "spec only" (root README originally said no code yet). The change begins the transition toward an implementable repo but does not complete 00-01.
- The bootstrap script is intentionally conservative: it checks for xcodegen and swift in PATH and prints actionable instructions if missing. It does not assume project.yml exists.
- The remaining heavy-lift items (project.yml, package targets, app skeleton, CI) are out-of-scope for a minimal-first iteration and should be planned next.

Next concrete actions (recommendations for the next iterations)
--------------------------------------------------------------
1. Create project.yml (XcodeGen) that defines targets: CORE (app), CORECore (Swift package), CORETests, COREUITests, and pins deployment target to macOS 14.0. (Estimated 2–4 hours)
2. Add minimal Swift package layout under Sources/ and Tests/ with a placeholder unit test that passes. (1–2 hours)
3. Commit these changes on a task branch and run ./scripts/bootstrap.sh to verify project generation and swift package resolve. (0.5–1 hour)
4. Add a CI workflow stub (.github/workflows/ci.yml) that runs swift test and xcodebuild build for scheme CORE. (1–2 hours)

What I will do next (planned next iteration)
-------------------------------------------
- Implement a minimal project.yml and a placeholder Swift package target (CORECore) so the bootstrap script can actually generate an Xcode workspace. This is the next smallest safe change that enables the app to be built.

If you want different next steps, tell me which deliverable to prioritize (project.yml vs CI vs app skeleton). Otherwise I'll implement project.yml + minimal Sources/ structure next.


Ralph iteration metadata
-----------------------
ralph.iteration: 1/25
ralph.task-dir: docs-plans-readme-md-need-fully-implement-create-app-based-on-documentatio



