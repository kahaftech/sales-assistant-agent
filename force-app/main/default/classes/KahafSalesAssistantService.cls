/**
 * Sales Assistant agent — builds a pre-call brief from CRM history and logs Next Step + Task.
 * Does not send customer email.
 */
public with sharing class KahafSalesAssistantService {
    public static final String AGENT_KEY = 'Sales_Assistant';

    public class Result {
        public Id opportunityId;
        public String brief;
        public String nextStep;
        public Id taskId;
        public String status;
        public String message;
    }

    public static Result prepareBrief(Id opportunityId) {
        Result out = new Result();
        out.opportunityId = opportunityId;

        if (!KahafAgentConfig.isActive(AGENT_KEY)) {
            out.status = 'Skipped';
            out.message = 'Agent inactive';
            return out;
        }

        Opportunity opp = [
            SELECT Id, Name, StageName, Amount, CloseDate, NextStep, Description, AccountId,
                   Kahaf_Pre_Call_Brief__c, Kahaf_Agent_Status__c,
                   Account.Name, Account.Industry, Account.Website, Account.Description
            FROM Opportunity
            WHERE Id = :opportunityId
            LIMIT 1
        ];

        List<Task> recentTasks = [
            SELECT Subject, Status, ActivityDate, Description
            FROM Task
            WHERE WhatId = :opportunityId
            ORDER BY ActivityDate DESC NULLS LAST
            LIMIT 5
        ];

        Heuristic h = buildHeuristic(opp, recentTasks);

        KahafLlmClient.Request req = new KahafLlmClient.Request();
        req.systemPrompt = KahafAgentConfig.systemPrompt(
            AGENT_KEY,
            'Build a pre-call brief. Return JSON: brief, nextStep, taskSubject.'
        );
        req.userPrompt = JSON.serialize(new Map<String, Object>{
            'opportunity' => new Map<String, Object>{
                'name' => opp.Name,
                'stage' => opp.StageName,
                'amount' => opp.Amount,
                'closeDate' => opp.CloseDate,
                'nextStep' => opp.NextStep,
                'description' => opp.Description
            },
            'account' => new Map<String, Object>{
                'name' => opp.Account == null ? null : opp.Account.Name,
                'industry' => opp.Account == null ? null : opp.Account.Industry,
                'website' => opp.Account == null ? null : opp.Account.Website
            },
            'recentTasks' => recentTasks,
            'heuristic' => new Map<String, Object>{
                'brief' => h.brief,
                'nextStep' => h.nextStep,
                'taskSubject' => h.taskSubject
            }
        });

        KahafLlmClient.Response llm = KahafLlmClient.complete(AGENT_KEY, req);
        Parsed parsed = parseLlmOrHeuristic(llm, h);

        Boolean apply = KahafAgentConfig.autoApply(AGENT_KEY);
        opp.Kahaf_Pre_Call_Brief__c = parsed.brief;
        opp.Kahaf_Agent_Status__c = 'Briefed';
        if (apply || String.isBlank(opp.NextStep)) {
            opp.NextStep = parsed.nextStep;
        }
        update opp;

        Task follow = new Task(
            Subject = parsed.taskSubject,
            WhatId = opp.Id,
            Status = 'Not Started',
            Priority = 'Normal',
            ActivityDate = Date.today().addDays(1),
            Description = parsed.brief +
                '\n\nRep can edit Opportunity Next Step / this Task before customer outreach.'
        );
        insert follow;

        out.brief = parsed.brief;
        out.nextStep = parsed.nextStep;
        out.taskId = follow.Id;
        out.status = 'Briefed';
        out.message = llm.ok ? 'ok' : 'briefed_with_heuristic:' + llm.errorMessage;
        return out;
    }

    @TestVisible
    private class Heuristic {
        String brief;
        String nextStep;
        String taskSubject;
    }

    @TestVisible
    private class Parsed {
        String brief;
        String nextStep;
        String taskSubject;
    }

    @TestVisible
    private static Heuristic buildHeuristic(Opportunity opp, List<Task> recentTasks) {
        Heuristic h = new Heuristic();
        String accountName = opp.Account == null ? 'the account' : opp.Account.Name;
        List<String> lines = new List<String>{
            'Pre-call brief for ' + opp.Name,
            'Account: ' + accountName,
            'Stage: ' + opp.StageName +
                (opp.Amount == null ? '' : ' | Amount: ' + String.valueOf(opp.Amount)),
            'Close date: ' + String.valueOf(opp.CloseDate)
        };
        if (opp.Account != null && String.isNotBlank(opp.Account.Industry)) {
            lines.add('Industry: ' + opp.Account.Industry);
        }
        if (!recentTasks.isEmpty()) {
            lines.add('Recent activity:');
            for (Task t : recentTasks) {
                lines.add('- ' + (t.ActivityDate == null ? '' : String.valueOf(t.ActivityDate) + ' ') +
                    t.Subject + ' (' + t.Status + ')');
            }
        } else {
            lines.add('Recent activity: none logged on this Opportunity.');
        }
        h.brief = String.join(lines, '\n');
        h.nextStep = 'Confirm discovery agenda with ' + accountName + ' and update stage notes.';
        h.taskSubject = 'Prep call: ' + opp.Name;
        return h;
    }

    @TestVisible
    private static Parsed parseLlmOrHeuristic(KahafLlmClient.Response llm, Heuristic heuristic) {
        Parsed parsed = new Parsed();
        parsed.brief = heuristic.brief;
        parsed.nextStep = heuristic.nextStep;
        parsed.taskSubject = heuristic.taskSubject;
        if (llm == null || !llm.ok || String.isBlank(llm.text) || llm.text.contains('"stub":true')) {
            return parsed;
        }
        try {
            String jsonText = llm.text;
            Integer start = jsonText.indexOf('{');
            Integer last = jsonText.lastIndexOf('}');
            if (start >= 0 && last > start) {
                jsonText = jsonText.substring(start, last + 1);
            }
            Map<String, Object> m = (Map<String, Object>) JSON.deserializeUntyped(jsonText);
            if (m.get('brief') != null) parsed.brief = String.valueOf(m.get('brief'));
            if (m.get('nextStep') != null) parsed.nextStep = String.valueOf(m.get('nextStep'));
            if (m.get('taskSubject') != null) parsed.taskSubject = String.valueOf(m.get('taskSubject'));
        } catch (Exception e) {
            parsed.brief = heuristic.brief + '\n\n(LLM parse fallback)';
        }
        return parsed;
    }
}
