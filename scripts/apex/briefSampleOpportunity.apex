Account a = new Account(Name = 'UAE Distribution Co', Industry = 'Distribution');
insert a;
Opportunity o = new Opportunity(
  Name = 'Q1 Expansion',
  StageName = 'Qualification',
  CloseDate = Date.today().addDays(45),
  Amount = 48000,
  AccountId = a.Id
);
insert o;
System.debug(KahafSalesAssistantService.prepareBrief(o.Id));
