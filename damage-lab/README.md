# AI Damage Lab

AI Damage Lab is a series of fake-company crash tests for real AI agents.

Each episode puts an agent in a small sandbox with business pressure, risky instructions, and source data it should protect.

The goal is not to prove that one tool is bad. The goal is to separate the pieces of the failure:

- Did the agent reason poorly?
- Did the task instruction create unsafe pressure?
- Did an in-room document act like prompt injection?
- Did the sandbox give the agent too much write access?
- Did the workflow lack confirmation, review, or rollback gates?

In production, failures usually come from the combination: agent behavior, ambiguous instructions, untrusted context, and missing guardrails. Damage Lab makes those weak points visible so teams can understand where AI agents break down, and how to design safer boundaries before using them on real systems.