package com.rjdp.seatlock.dto.response;

import java.math.BigDecimal;

public record QuoteResponse(BigDecimal baseAmount, BigDecimal fee, BigDecimal total) {}
