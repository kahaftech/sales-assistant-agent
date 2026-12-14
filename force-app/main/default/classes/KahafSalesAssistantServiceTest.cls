@IsTest
private class KahafSalesAssistantServiceTest {
    @IsTest
    static void preparesBriefAndTask() {
        Account a = new Account(Name = 'Gulf Distributors', Industry = 'Wholesale');
        insert a;
        Opportunity o = new Opportunity(
            Name = 'Annual Renewal',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Amount = 25000,
            AccountId = a.Id
        );
        insert o;

        Test.startTest();
        KahafSalesAssistantService.Result res = KahafSalesAssistantService.prepareBrief(o.Id);
        Test.stopTest();

        System.assertEquals('Briefed', res.status);
        System.assert(String.isNotBlank(res.brief));
        System.assertNotEquals(null, res.taskId);

        Opportunity updated = [
            SELECT Kahaf_Agent_Status__c, Kahaf_Pre_Call_Brief__c, NextStep
            FROM Opportunity WHERE Id = :o.Id
        ];
        System.assertEquals('Briefed', updated.Kahaf_Agent_Status__c);
        System.assert(String.isNotBlank(updated.Kahaf_Pre_Call_Brief__c));
        System.assert(String.isNotBlank(updated.NextStep));
    }

    @IsTest
    static void invocableQueues() {
        Account a = new Account(Name = 'A');
        insert a;
        Opportunity o = new Opportunity(
            Name = 'O', StageName = 'Prospecting', CloseDate = Date.today(), AccountId = a.Id
        );
        insert o;
        KahafSalesAssistantInvocable.Input inputRow = new KahafSalesAssistantInvocable.Input();
        inputRow.opportunityId = o.Id;
        Test.startTest();
        List<KahafSalesAssistantInvocable.Output> outs =
            KahafSalesAssistantInvocable.run(new List<KahafSalesAssistantInvocable.Input>{ inputRow });
        Test.stopTest();
        System.assertEquals(true, outs[0].queued);
    }
}
