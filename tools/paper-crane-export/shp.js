JSON.stringify(__shapes,(k,v) => typeof v === 'number' ? +v.toFixed(5) : v)
