package com.rjdp.seatlock.service;

import com.rjdp.seatlock.common.config.PricingProperties;
import com.rjdp.seatlock.dto.response.QuoteResponse;
import org.springframework.stereotype.Service;
import java.math.BigDecimal;
import java.math.RoundingMode;

@Service
public class PricingService {

    private final PricingProperties pricingProperties;

    public PricingService(PricingProperties pricingProperties) {
        this.pricingProperties = pricingProperties;
    }

    public QuoteResponse calculateQuote(BigDecimal basePrice, int seats){

        // baseAmount = basePrice * seats
        BigDecimal baseAmount = basePrice.multiply(BigDecimal.valueOf(seats))
                .setScale(2, RoundingMode.HALF_UP);
        // fee = baseAmount * feeRate
        BigDecimal fee = baseAmount.multiply(pricingProperties.feeRate())
                .setScale(2, RoundingMode.HALF_UP);

        // total = baseAmount + fee
        BigDecimal total = baseAmount.add(fee)
                .setScale(2, RoundingMode.HALF_UP);

        return new QuoteResponse(baseAmount, fee, total);
    }

}
