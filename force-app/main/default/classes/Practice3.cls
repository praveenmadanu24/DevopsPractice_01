public with sharing class DiscountCalculator {
    /**
     * Returns the price after applying a discount.
     * discountPercent must be between 0 and 100.
     */
    public static Decimal applyDiscount(Decimal price, Decimal discountPercent) {
        if (price == null || price < 0) {
            throw new IllegalArgumentException('Price must be zero or greater.');
        }
        if (discountPercent == null || discountPercent < 0 || discountPercent > 100) {
            throw new IllegalArgumentException('Discount must be between 0 and 100.');
        }

        return (price * (100 - discountPercent) / 100)
            .setScale(2, RoundingMode.HALF_UP);
    }
}
/*Sample apex class to demonstrate the use of the DiscountCalculator class
Modifying 1
Cherry pick command
Practicing Git commands on 21st December2026
Git Commands Practice*/
