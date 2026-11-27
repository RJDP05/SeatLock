package com.rjdp.SeatLock.service;

import com.rjdp.SeatLock.config.PricingProperties;
import com.rjdp.SeatLock.dto.response.QuoteResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;

@Service
public class PricingService {

    private final PricingProperties pricingProperties;

    public PricingService(PricingProperties pricingProperties) {
        this.pricingProperties = pricingProperties;
    }

    public QuoteResponse calculateQuote(BigDecimal basePriceInput, int seatsInput){

        // baseAmount = basePrice * seats
        BigDecimal baseAmount = basePriceInput.multiply(BigDecimal.valueOf(seatsInput))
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
