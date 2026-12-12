package com.rjdp.seatlock.pricing.controller;

import com.rjdp.seatlock.dto.response.QuoteResponse;
import com.rjdp.seatlock.service.PricingService;
import jakarta.validation.constraints.Positive;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;

@RestController
@RequestMapping("/api/pricing")
public class PricingController {

    private final PricingService pricingService;

    public PricingController(PricingService pricingService) {
        this.pricingService = pricingService;
    }

    @GetMapping
    public QuoteResponse pricingQuote(@RequestParam @Positive BigDecimal basePrice, @RequestParam @Positive int seats) {
        return pricingService.calculateQuote(basePrice, seats);
    }
}
