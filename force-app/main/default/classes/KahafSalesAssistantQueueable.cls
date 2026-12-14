public with sharing class KahafSalesAssistantQueueable implements Queueable {
    private List<Id> opportunityIds;
    public KahafSalesAssistantQueueable(List<Id> opportunityIds) {
        this.opportunityIds = opportunityIds == null ? new List<Id>() : opportunityIds;
    }
    public void execute(QueueableContext context) {
        for (Id opportunityId : opportunityIds) {
            try {
                KahafSalesAssistantService.prepareBrief(opportunityId);
            } catch (Exception e) {
                try {
                    update new Opportunity(
                        Id = opportunityId,
                        Kahaf_Agent_Status__c = 'Error',
                        Kahaf_Pre_Call_Brief__c = e.getMessage()
                    );
                } catch (Exception ignore) {
                }
            }
        }
    }
}
