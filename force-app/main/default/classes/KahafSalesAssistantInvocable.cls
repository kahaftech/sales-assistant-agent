public with sharing class KahafSalesAssistantInvocable {
    public class Input {
        @InvocableVariable(required=true label='Opportunity Id')
        public Id opportunityId;
    }
    public class Output {
        @InvocableVariable(label='Queued')
        public Boolean queued;
        @InvocableVariable(label='Message')
        public String message;
    }

    @InvocableMethod(
        label='Kahaf: Prepare Opportunity Brief'
        description='Queues the Kahaf Sales Assistant agent.'
        category='Kahaf Tech'
    )
    public static List<Output> run(List<Input> inputs) {
        List<Id> ids = new List<Id>();
        for (Input inputRow : inputs) {
            if (inputRow != null && inputRow.opportunityId != null) ids.add(inputRow.opportunityId);
        }
        if (!ids.isEmpty()) System.enqueueJob(new KahafSalesAssistantQueueable(ids));
        List<Output> outs = new List<Output>();
        for (Integer i = 0; i < inputs.size(); i++) {
            Output o = new Output();
            o.queued = !ids.isEmpty();
            o.message = o.queued ? 'Queued Sales Assistant' : 'No Opportunity Id';
            outs.add(o);
        }
        return outs;
    }
}
