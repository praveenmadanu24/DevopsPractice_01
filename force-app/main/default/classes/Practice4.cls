public with sharing class OpportunityCreationService {
    public class Request {
        public String opportunityName;
        public Id accountId;
        public Date closeDate;
        public String stageName;
        public List<LineItemRequest> products;
    }

    public class LineItemRequest {
        public Id pricebookEntryId;
        public Decimal quantity;
        public Decimal salesPrice;
    }

    public class Result {
        public Id opportunityId;
        public String message;
    }

    public class ServiceException extends Exception {}

    /**
     * Creates one Opportunity and adds the requested products.
     * The caller must provide PricebookEntry IDs from the same currency
     * and price book intended for the Opportunity.
     */
    public static Result createOpportunity(Request requestData) {
        validateRequest(requestData);

        Savepoint transactionStart = Database.setSavepoint();

        try {
            Opportunity opportunityRecord = new Opportunity(
                Name = requestData.opportunityName.trim(),
                AccountId = requestData.accountId,
                CloseDate = requestData.closeDate,
                StageName = requestData.stageName
            );

            insert opportunityRecord;

            Set<Id> requestedEntryIds = new Set<Id>();
            for (LineItemRequest line : requestData.products) {
                requestedEntryIds.add(line.pricebookEntryId);
            }

            Map<Id, PricebookEntry> entriesById = new Map<Id, PricebookEntry>([
                SELECT Id, Product2.Name, IsActive, Pricebook2.IsActive,
                       CurrencyIsoCode, UnitPrice
                FROM PricebookEntry
                WHERE Id IN :requestedEntryIds
            ]);

            List<OpportunityLineItem> lineItems =
                new List<OpportunityLineItem>();

            for (LineItemRequest line : requestData.products) {
                PricebookEntry entry = entriesById.get(line.pricebookEntryId);

                if (entry == null || !entry.IsActive || !entry.Pricebook2.IsActive) {
                    throw new ServiceException(
                        'A requested product price is missing or inactive.'
                    );
                }

                Decimal unitPrice = line.salesPrice == null
                    ? entry.UnitPrice
                    : line.salesPrice;

                lineItems.add(new OpportunityLineItem(
                    OpportunityId = opportunityRecord.Id,
                    PricebookEntryId = entry.Id,
                    Quantity = line.quantity,
                    UnitPrice = unitPrice
                ));
            }

            // An Opportunity must use the same price book as its line items.
            PricebookEntry firstEntry =
                entriesById.get(requestData.products[0].pricebookEntryId);

            opportunityRecord.Pricebook2Id = firstEntry.Pricebook2Id;
            update opportunityRecord;

            insert lineItems;

            Result response = new Result();
            response.opportunityId = opportunityRecord.Id;
            response.message = 'Opportunity and products created successfully.';
            return response;
        } catch (Exception e) {
            Database.rollback(transactionStart);

            if (e instanceof ServiceException) {
                throw e;
            }

            throw new ServiceException(
                'Could not create the Opportunity: ' + e.getMessage()
            );
        }
    }

    private static void validateRequest(Request requestData) {
        if (requestData == null) {
            throw new ServiceException('Request data is required.');
        }
        if (String.isBlank(requestData.opportunityName)) {
            throw new ServiceException('Opportunity name is required.');
        }
        if (requestData.accountId == null) {
            throw new ServiceException('An Account is required.');
        }
        if (requestData.closeDate == null) {
            throw new ServiceException('Close date is required.');
        }
        if (String.isBlank(requestData.stageName)) {
            throw new ServiceException('Opportunity stage is required.');
        }
        if (requestData.products == null || requestData.products.isEmpty()) {
            throw new ServiceException('Add at least one product.');
        }

        Set<Id> entryIds = new Set<Id>();

        for (LineItemRequest line : requestData.products) {
            if (line == null || line.pricebookEntryId == null) {
                throw new ServiceException(
                    'Each product needs a Pricebook Entry ID.'
                );
            }
            if (line.quantity == null || line.quantity <= 0) {
                throw new ServiceException(
                    'Each product quantity must be greater than zero.'
                );
            }
            if (line.salesPrice != null && line.salesPrice < 0) {
                throw new ServiceException(
                    'Sales price cannot be negative.'
                );
            }
            if (entryIds.contains(line.pricebookEntryId)) {
                throw new ServiceException(
                    'The same product price cannot be added twice.'
                );
            }

            entryIds.add(line.pricebookEntryId);
        }
    }
}
Modifying 2