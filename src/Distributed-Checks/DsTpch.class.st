"
I compute the 22 queries of the TPC-H benchmark, and compare what comes out with the answers of DuckDB for the same tables.

The script `checks/tpch.py` writes the tables and the answers to a directory. The text of each query is there too.

```smalltalk
DsPool workers: 4 do: [ :pool |
	(DsTpch on: '/tmp/tpch' in: pool) report ]
```

Amounts of money and quantities have two decimals in the tables. I read them as integers of hundredths, so that every sum is exact. The names of the variables say nothing of it: a product of two of them is in ten thousandths, which the last step of a query divides away.
"
Class {
	#name : 'DsTpch',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'directory'
	],
	#category : 'Distributed-Checks-Queries',
	#package : 'Distributed-Checks',
	#tag : 'Queries'
}

{ #category : 'instance creation' }
DsTpch class >> on: aDirectory in: aPool [

	^ self new
		  setDirectory: aDirectory asFileReference pool: aPool;
		  yourself
]

{ #category : 'comparing' }
DsTpch >> answerOf: anInteger [
	"Answer the rows that DuckDB answered, as strings."

	| parser |
	parser := DsCsvParser on: (DsCsvFormat new separator: $|).
	^ (directory / ('q{1}.csv' format: { (anInteger printPaddedWith: $0 to: 2) })) contents lines allButFirst collect: [ :each |
		  parser rowOf: each ]
]

{ #category : 'comparing' }
DsTpch >> check: anInteger [
	"Answer nil when the rows of the query are those of DuckDB, or a text that says what differs."

	| rows expected |
	rows := self perform: ('q' , anInteger printString) asSymbol.
	expected := self answerOf: anInteger.
	rows size = expected size ifFalse: [
			^ '{1} rows instead of {2}' format: {
					  rows size.
					  expected size } ].
	(self columnsInOrder at: anInteger ifAbsent: [ #(  ) ]) ifNotEmpty: [ :columns | "The query leaves open the order of rows that are equal in these columns."
			rows with: expected do: [ :row :other |
					columns do: [ :each |
							(self is: (row at: each) theSameAs: (other at: each)) ifFalse: [
									^ '{1} is not in the place of {2}' format: {
											  row.
											  other } ] ] ].
			rows := rows sorted: [ :a :b | a first <= b first ].
			expected := expected sorted: [ :a :b | a first asInteger <= b first asInteger ] ].
	rows with: expected do: [ :row :other |
			(row size = other size and: [ (1 to: row size) allSatisfy: [ :each | self is: (row at: each) theSameAs: (other at: each) ] ])
				ifFalse: [
						^ '{1} instead of {2}' format: {
								  row.
								  other } ] ].
	^ nil
]

{ #category : 'comparing' }
DsTpch >> columnsInOrder [
	"The queries whose order leaves ties, with the columns that they sort by."

	^ { (11 -> #( 2 )) } asDictionary
]

{ #category : 'comparing' }
DsTpch >> is: aValue theSameAs: aString [
	"Integers, strings and dates are equal. For other numbers DuckDB prints a decimal or a float: both agree to twelve digits, of the 15 to 17 that a float has."

	| expected |
	aValue isString ifTrue: [ ^ aValue = aString ].
	aValue isInteger ifTrue: [ (aString includes: $.) ifFalse: [ ^ aValue printString = aString ] ].
	expected := (NumberParser on: aString) nextNumber.
	^ (aValue - expected) abs <= (expected abs * 1.0e-12)
]

{ #category : 'tables' }
DsTpch >> nations [
	"The key of each nation and its name."

	^ (self table: 'nation' columns: {
			   (1 -> #integer).
			   (2 -> #string) }) collect: [ :row | row first -> row second ]
]

{ #category : 'tables' }
DsTpch >> nationsOf: aRegionName [
	"Answer the names by key of the nations of a region. Few enough to go to all the workers inside a block."

	| region |
	region := ((self table: 'region' columns: {
			            (1 -> #integer).
			            (2 -> #string) }) select: [ :row | row second = aRegionName ]) first first.
	^ (((self table: 'nation' columns: {
			     (1 -> #integer).
			     (2 -> #string).
			     (3 -> #integer) }) select: [ :row | row third = region ]) collect: [ :row | row first -> row second ]) asDictionary
]

{ #category : 'queries' }
DsTpch >> q1 [
	"Pricing summary: sums and averages of the lines by return flag and line status."

	| lines |
	lines := (self table: 'lineitem' columns: {
			          (9 -> #string).
			          (10 -> #string).
			          (5 -> #hundredths).
			          (6 -> #hundredths).
			          (7 -> #hundredths).
			          (8 -> #hundredths).
			          (11 -> #string) }) select: [ :row | row last <= '1998-09-02' ].
	^ (((lines collect: [ :row |
			     | price discounted |
			     price := row at: 4.
			     discounted := price * (100 - (row at: 5)).
			     {
				     row first.
				     row second } -> {
				     row third.
				     price.
				     discounted.
				     (discounted * (100 + (row at: 6))).
				     (row at: 5).
				     1 } ]) reduceByKey: [ :a :b | a with: b collect: [ :one :other | one + other ] ]) sorted: [ :a :b |
		   a key first < b key first or: [ a key first = b key first and: [ a key second <= b key second ] ] ]) asArray collect: [ :each |
			  | sums count |
			  sums := each value.
			  count := sums last.
			  each key , {
				  (sums first / 100).
				  (sums second / 100).
				  (sums third / 10000).
				  (sums fourth / 1000000).
				  (sums first / 100 / count).
				  (sums second / 100 / count).
				  (sums fifth / 100 / count).
				  count } ]
]

{ #category : 'queries' }
DsTpch >> q10 [
	"The customers who sent back most, in a quarter."

	| names returned orders customers revenue |
	names := self nations asDictionary.
	returned := ((self table: 'lineitem' columns: {
			              (1 -> #integer).
			              (6 -> #hundredths).
			              (7 -> #hundredths).
			              (9 -> #string) }) select: [ :row | row last = 'R' ]) collect: [ :row |
		            row first -> (row second * (100 - row third)) ].
	orders := ((self table: 'orders' columns: {
			            (1 -> #integer).
			            (2 -> #integer).
			            (5 -> #string) }) select: [ :row | row third >= '1993-10-01' and: [ row third < '1994-01-01' ] ]) collect: [ :row |
		          row first -> row second ].
	customers := (self table: 'customer' columns: {
			              (1 -> #integer).
			              (2 -> #string).
			              (6 -> #hundredths).
			              (4 -> #integer).
			              (3 -> #string).
			              (5 -> #string).
			              (8 -> #string) }) collect: [ :row | row first -> row allButFirst ].
	revenue := ((returned join: orders) collect: [ :each | each value second -> each value first ]) reduceByKey: [ :a :b | a + b ].
	^ (((revenue join: customers) sorted: [ :a :b | a value first >= b value first ]) first: 20) collect: [ :each |
			  | customer |
			  customer := each value second.
			  {
				  each key.
				  customer first.
				  (each value first / 10000).
				  (customer second / 100).
				  (names at: customer third) } , (customer last: 3) ]
]

{ #category : 'queries' }
DsTpch >> q11 [
	"The parts that are worth most in the stocks of Germany."

	| names suppliers values total |
	names := self nations asDictionary.
	suppliers := ((self table: 'supplier' columns: {
			               (1 -> #integer).
			               (4 -> #integer) }) select: [ :row | (names at: row second) = 'GERMANY' ]) collect: [ :row | row first -> true ].
	values := (((self table: 'partsupp' columns: {
			             (2 -> #integer).
			             (1 -> #integer).
			             (3 -> #integer).
			             (4 -> #hundredths) }) collect: [ :row |
			            row first -> {
				            row second.
				            (row third * row fourth) } ]) join: suppliers) collect: [ :each |
		          each value first first -> each value first second ].
	total := values values sum.
	^ (((values reduceByKey: [ :a :b | a + b ]) select: [ :each | each value * 10000 > total ]) sorted: [ :a :b | a value >= b value ])
		  asArray collect: [ :each |
			  {
				  each key.
				  (each value / 100) } ]
]

{ #category : 'queries' }
DsTpch >> q12 [
	"The late lines sent by mail and by ship, for urgent orders and for others."

	| lines orders |
	lines := ((self table: 'lineitem' columns: {
			           (1 -> #integer).
			           (11 -> #string).
			           (12 -> #string).
			           (13 -> #string).
			           (15 -> #string) }) select: [ :row |
			          (#( 'MAIL' 'SHIP' ) includes: row last) and: [
				          row third < row fourth and: [
					          row second < row third and: [ row fourth >= '1994-01-01' and: [ row fourth < '1995-01-01' ] ] ] ] ]) collect: [
		         :row | row first -> row last ].
	orders := (self table: 'orders' columns: {
			           (1 -> #integer).
			           (6 -> #string) }) collect: [ :row | row first -> (#( '1-URGENT' '2-HIGH' ) includes: row second) ].
	^ ((((lines join: orders) collect: [ :each |
			     each value first -> (each value second
				      ifTrue: [ #( 1 0 ) ]
				      ifFalse: [ #( 0 1 ) ]) ]) reduceByKey: [ :a :b |
			    {
				    (a first + b first).
				    (a second + b second) } ]) sorted: [ :a :b | a key <= b key ]) asArray collect: [ :each | { each key } , each value ]
]

{ #category : 'queries' }
DsTpch >> q13 [
	"How many customers have how many orders."

	| counts customers |
	counts := (((self table: 'orders' columns: {
			             (2 -> #integer).
			             (9 -> #string) }) reject: [ :row |
			            | index |
			            index := row second findString: 'special'.
			            index > 0 and: [ (row second findString: 'requests' startingAt: index + 7) > 0 ] ]) collect: [ :row |
		           row first -> 1 ]) reduceByKey: [ :a :b | a + b ].
	customers := (self table: 'customer' columns: { (1 -> #integer) }) collect: [ :row | row first -> true ].
	^ ((((customers leftJoin: counts) collect: [ :each | (each value second ifNil: [ 0 ]) -> 1 ]) reduceByKey: [ :a :b | a + b ])
		   sorted: [ :a :b | a value > b value or: [ a value = b value and: [ a key >= b key ] ] ]) asArray collect: [ :each |
			  {
				  each key.
				  each value } ]
]

{ #category : 'queries' }
DsTpch >> q14 [
	"The share of the parts in promotion in what a month brought."

	| lines parts sums |
	lines := ((self table: 'lineitem' columns: {
			           (2 -> #integer).
			           (6 -> #hundredths).
			           (7 -> #hundredths).
			           (11 -> #string) }) select: [ :row | row last >= '1995-09-01' and: [ row last < '1995-10-01' ] ]) collect: [ :row |
		         row first -> (row second * (100 - row third)) ].
	parts := (self table: 'part' columns: {
			          (1 -> #integer).
			          (5 -> #string) }) collect: [ :row | row first -> (row second beginsWith: 'PROMO') ].
	sums := (lines join: parts)
		        inject: #( 0 0 )
		        into: [ :sum :each |
				        {
					        (each value second
						         ifTrue: [ sum first + each value first ]
						         ifFalse: [ sum first ]).
					        (sum second + each value first) } ]
		        combine: [ :a :b |
				        {
					        (a first + b first).
					        (a second + b second) } ].
	^ { { (100 * sums first / sums second) } }
]

{ #category : 'queries' }
DsTpch >> q15 [
	"The supplier who sold most in a quarter."

	| revenue most suppliers |
	revenue := (((self table: 'lineitem' columns: {
			              (3 -> #integer).
			              (6 -> #hundredths).
			              (7 -> #hundredths).
			              (11 -> #string) }) select: [ :row | row last >= '1996-01-01' and: [ row last < '1996-04-01' ] ]) collect: [ :row |
		            row first -> (row second * (100 - row third)) ]) reduceByKey: [ :a :b | a + b ].
	most := revenue values max.
	suppliers := (self table: 'supplier' columns: {
			              (1 -> #integer).
			              (2 -> #string).
			              (3 -> #string).
			              (5 -> #string) }) collect: [ :row | row first -> row ].
	^ ((suppliers join: (revenue select: [ :each | each value = most ])) sorted: [ :a :b | a key <= b key ]) asArray collect: [ :each |
		  each value first , { (each value second / 10000) } ]
]

{ #category : 'queries' }
DsTpch >> q16 [
	"How many suppliers without complaint offer each kind of part."

	| refused parts offers kinds |
	refused := (((self table: 'supplier' columns: {
			              (1 -> #integer).
			              (7 -> #string) }) select: [ :row |
			             | index |
			             index := row second findString: 'Customer'.
			             index > 0 and: [ (row second findString: 'Complaints' startingAt: index + 8) > 0 ] ]) collect: [ :row | row first ])
		           asSet.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (4 -> #string).
			           (5 -> #string).
			           (6 -> #integer) }) select: [ :row |
			          row second ~= 'Brand#45' and: [
				          (row third beginsWith: 'MEDIUM POLISHED') not and: [ #( 49 14 23 45 19 3 36 9 ) includes: row fourth ] ] ])
		         collect: [ :row | row first -> row allButFirst ].
	offers := ((self table: 'partsupp' columns: {
			            (1 -> #integer).
			            (2 -> #integer) }) reject: [ :row | refused includes: row second ]) collect: [ :row | row first -> row second ].
	kinds := ((offers join: parts) collect: [ :each | each value second copyWith: each value first ]) distinct collect: [ :each |
		         (each first: 3) -> 1 ].
	kinds := (kinds reduceByKey: [ :a :b | a + b ]) collect: [ :each | each key copyWith: each value ].
	^ (kinds sorted: [ :a :b |
			   a last > b last or: [
					   a last = b last and: [
						   a first < b first or: [
							   a first = b first and: [ a second < b second or: [ a second = b second and: [ a third <= b third ] ] ] ] ] ] ]) asArray
]

{ #category : 'queries' }
DsTpch >> q17 [
	"What small orders of some parts bring in a year."

	| parts lines |
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (4 -> #string).
			           (7 -> #string) }) select: [ :row | row second = 'Brand#23' and: [ row third = 'MED BOX' ] ]) collect: [ :row |
		         row first -> true ].
	lines := (self table: 'lineitem' columns: {
			          (2 -> #integer).
			          (5 -> #hundredths).
			          (6 -> #hundredths) }) collect: [ :row |
			         row first -> {
				         row second.
				         row third } ].
	^ { { (((lines join: parts) groupByKey sum: [ :each |
			    | total |
			    total := each value inject: 0 into: [ :sum :pair | sum + pair first first ].
			    each value inject: 0 into: [ :sum :pair |
					    pair first first * 5 * each value size < total
						    ifTrue: [ sum + pair first second ]
						    ifFalse: [ sum ] ] ]) / 700) } }
]

{ #category : 'queries' }
DsTpch >> q18 [
	"The customers of the largest orders."

	| large orders customers |
	large := (((self table: 'lineitem' columns: {
			            (1 -> #integer).
			            (5 -> #hundredths) }) collect: [ :row | row first -> row second ]) reduceByKey: [ :a :b | a + b ]) select: [ :each |
		         each value > 30000 ].
	orders := (self table: 'orders' columns: {
			           (1 -> #integer).
			           (2 -> #integer).
			           (5 -> #string).
			           (4 -> #hundredths) }) collect: [ :row | row first -> row ].
	customers := (self table: 'customer' columns: {
			              (1 -> #integer).
			              (2 -> #string) }) collect: [ :row | row first -> row second ].
	^ (((((orders join: large) collect: [ :each |
			      each value first second -> {
				      each value first.
				      each value second } ]) join: customers) collect: [ :each |
			    | order |
			    order := each value first first.
			    {
				    each value second.
				    each key.
				    order first.
				    order third.
				    (order fourth / 100).
				    (each value first second / 100) } ]) sorted: [ :a :b |
		   a fifth > b fifth or: [ a fifth = b fifth and: [ a fourth <= b fourth ] ] ]) first: 100
]

{ #category : 'queries' }
DsTpch >> q19 [
	"What some parts brought that came by air, in some containers and quantities."

	| parts lines offers |
	offers := {
		          ('Brand#12' -> #( #( 'SM CASE' 'SM BOX' 'SM PACK' 'SM PKG' ) 100 5 )).
		          ('Brand#23' -> #( #( 'MED BAG' 'MED BOX' 'MED PKG' 'MED PACK' ) 1000 10 )).
		          ('Brand#34' -> #( #( 'LG CASE' 'LG BOX' 'LG PACK' 'LG PKG' ) 2000 15 )) } asDictionary.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (4 -> #string).
			           (6 -> #integer).
			           (7 -> #string) }) select: [ :row |
			          (offers includesKey: row second) and: [
					          | offer |
					          offer := offers at: row second.
					          (row third between: 1 and: offer third) and: [ offer first includes: row fourth ] ] ]) collect: [ :row |
		         row first -> (offers at: row second) second ].
	lines := ((self table: 'lineitem' columns: {
			           (2 -> #integer).
			           (5 -> #hundredths).
			           (6 -> #hundredths).
			           (7 -> #hundredths).
			           (14 -> #string).
			           (15 -> #string) }) select: [ :row |
		          (#( 'AIR' 'AIR REG' ) includes: row last) and: [ row fifth = 'DELIVER IN PERSON' ] ]) collect: [ :row |
			         row first -> {
				         row second.
				         (row third * (100 - row fourth)) } ].
	^ { { ((((lines join: parts) select: [ :each | each value first first between: each value second and: each value second + 1000 ])
		    sum: [ :each | each value first second ]) / 10000) } }
]

{ #category : 'queries' }
DsTpch >> q2 [
	"The European suppliers with the lowest cost for some parts."

	| nations parts suppliers offers |
	nations := self nationsOf: 'EUROPE'.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (3 -> #string).
			           (5 -> #string).
			           (6 -> #integer) }) select: [ :row | row last = 15 and: [ row third endsWith: 'BRASS' ] ]) collect: [ :row |
		         row first -> row second ].
	suppliers := ((self table: 'supplier' columns: {
			               (1 -> #integer).
			               (4 -> #integer).
			               (6 -> #hundredths).
			               (2 -> #string).
			               (3 -> #string).
			               (5 -> #string).
			               (7 -> #string) }) select: [ :row | nations includesKey: row second ]) collect: [ :row |
			             row first -> {
				             row third.
				             row fourth.
				             (nations at: row second).
				             row fifth.
				             row sixth.
				             row last } ].
	offers := (((self table: 'partsupp' columns: {
			             (1 -> #integer).
			             (2 -> #integer).
			             (4 -> #hundredths) }) collect: [ :row |
			            row second -> {
				            row first.
				            row third } ]) join: suppliers) collect: [ :each |
			          each value first first -> {
				          each value first second.
				          each value second } ].
	^ ((((offers join: parts) groupByKey flatCollect: [ :each |
			     | lowest |
			     lowest := each value inject: SmallInteger maxVal into: [ :min :pair | min min: pair first first ].
			     (each value select: [ :pair | pair first first = lowest ]) collect: [ :pair |
					     | supplier |
					     supplier := pair first second.
					     {
						     supplier first.
						     supplier second.
						     supplier third.
						     each key.
						     pair second.
						     supplier fourth.
						     supplier fifth.
						     supplier sixth } ] ]) sorted: [ :a :b |
			    a first > b first or: [
					    a first = b first and: [
						    a third < b third or: [
							    a third = b third and: [ a second < b second or: [ a second = b second and: [ a fourth <= b fourth ] ] ] ] ] ] ])
		   first: 100) collect: [ :row | { (row first / 100) } , row allButFirst ]
]

{ #category : 'queries' }
DsTpch >> q20 [
	"The Canadian suppliers with too much of some parts."

	| names parts sent stocks suppliers wanted |
	names := self nations asDictionary.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (2 -> #string) }) select: [ :row | row second beginsWith: 'forest' ]) collect: [ :row | row first -> true ].
	sent := (((self table: 'lineitem' columns: {
			           (2 -> #integer).
			           (3 -> #integer).
			           (5 -> #hundredths).
			           (11 -> #string) }) select: [ :row | row last >= '1994-01-01' and: [ row last < '1995-01-01' ] ]) collect: [ :row |
			         {
				         row first.
				         row second } -> row third ]) reduceByKey: [ :a :b | a + b ].
	stocks := (self table: 'partsupp' columns: {
			           (1 -> #integer).
			           (2 -> #integer).
			           (3 -> #integer) }) collect: [ :row |
			          row first -> {
				          row second.
				          row third } ].
	stocks := (stocks join: parts) collect: [ :each |
			          {
				          each key.
				          each value first first } -> each value first second ].
	wanted := (stocks join: sent) select: [ :each | each value first * 200 > each value second ].
	wanted := (wanted collect: [ :each | each key second ]) distinct collect: [ :each | each -> true ].
	suppliers := ((self table: 'supplier' columns: {
			               (1 -> #integer).
			               (4 -> #integer).
			               (2 -> #string).
			               (3 -> #string) }) select: [ :row | (names at: row second) = 'CANADA' ]) collect: [ :row |
		             row first -> (row last: 2) ].
	^ (((suppliers join: wanted) collect: [ :each | each value first ]) sorted: [ :a :b | a first <= b first ]) asArray
]

{ #category : 'queries' }
DsTpch >> q21 [
	"The Saudi suppliers who alone made orders late."

	| sellers names orders lines guilty counts |
	sellers := self supplierNations.
	names := (self table: 'supplier' columns: {
			          (1 -> #integer).
			          (2 -> #string) }) collect: [ :row | row first -> row second ].
	orders := ((self table: 'orders' columns: {
			            (1 -> #integer).
			            (3 -> #string) }) select: [ :row | row second = 'F' ]) collect: [ :row | row first -> true ].
	lines := (self table: 'lineitem' columns: {
			          (1 -> #integer).
			          (3 -> #integer).
			          (12 -> #string).
			          (13 -> #string) }) collect: [ :row |
			         row first -> {
				         row second.
				         (row fourth > row third) } ].
	guilty := (lines cogroup: orders) flatCollect: [ :each |
			          | all late |
			          all := each value first.
			          late := all select: [ :line | line second ] thenCollect: [ :line | line first ].
			          (each value second isNotEmpty and: [
				           late asSet size = 1 and: [ (all collect: [ :line | line first ] as: Set) size > 1 ] ])
				          ifTrue: [ late select: [ :seller | (sellers at: seller) = 'SAUDI ARABIA' ] ]
				          ifFalse: [ #(  ) ] ].
	counts := (guilty collect: [ :seller | seller -> 1 ]) reduceByKey: [ :a :b | a + b ].
	^ (((counts join: names) collect: [ :each |
			    {
				    each value second.
				    each value first } ]) sorted: [ :a :b | a second > b second or: [ a second = b second and: [ a first <= b first ] ] ])
		  first: 100
]

{ #category : 'queries' }
DsTpch >> q22 [
	"The customers with money and without orders, by the code of their country."

	| customers average orders idle |
	customers := ((self table: 'customer' columns: {
			               (1 -> #integer).
			               (5 -> #string).
			               (6 -> #hundredths) }) collect: [ :row |
			              row first -> {
				              (row second first: 2).
				              row third } ]) select: [ :each | #( '13' '31' '23' '29' '30' '18' '17' ) includes: each value first ].
	average := (customers select: [ :each | each value second > 0 ])
		           inject: #( 0 0 )
		           into: [ :sum :each |
				           {
					           (sum first + each value second).
					           (sum second + 1) } ]
		           combine: [ :a :b |
				           {
					           (a first + b first).
					           (a second + b second) } ].
	average := average first / average second.
	orders := ((self table: 'orders' columns: { (2 -> #integer) }) collect: [ :row | row first ]) distinct collect: [ :each |
		          each -> true ].
	idle := ((customers select: [ :each | each value second > average ]) leftJoin: orders) select: [ :each | each value second isNil ].
	idle := (idle collect: [ :each |
			         | customer |
			         customer := each value first.
			         customer first -> {
				         1.
				         customer second } ]) reduceByKey: [ :a :b |
			        {
				        (a first + b first).
				        (a second + b second) } ].
	^ (idle sorted: [ :a :b | a key <= b key ]) asArray collect: [ :each |
			  {
				  each key asInteger.
				  each value first.
				  (each value second / 100) } ]
]

{ #category : 'queries' }
DsTpch >> q3 [
	"The orders not yet sent that are worth most."

	| customers orders revenue |
	customers := ((self table: 'customer' columns: {
			               (1 -> #integer).
			               (7 -> #string) }) select: [ :row | row second = 'BUILDING' ]) collect: [ :row | row first -> true ].
	orders := (((self table: 'orders' columns: {
			             (2 -> #integer).
			             (1 -> #integer).
			             (5 -> #string).
			             (8 -> #integer) }) select: [ :row | row third < '1995-03-15' ]) collect: [ :row | row first -> row allButFirst ])
		          join: customers.
	revenue := ((self table: 'lineitem' columns: {
			             (1 -> #integer).
			             (6 -> #hundredths).
			             (7 -> #hundredths).
			             (11 -> #string) }) select: [ :row | row last > '1995-03-15' ]) collect: [ :row |
		           row first -> (row second * (100 - row third)) ].
	^ ((((revenue reduceByKey: [ :a :b | a + b ]) join:
		     (orders collect: [ :each | each value first first -> each value first allButFirst ])) sorted: [ :a :b |
		    a value first > b value first or: [ a value first = b value first and: [ a value second first <= b value second first ] ] ])
		   first: 10) collect: [ :each |
			  {
				  each key.
				  (each value first / 10000).
				  each value second first.
				  each value second second } ]
]

{ #category : 'queries' }
DsTpch >> q4 [
	"The orders of a quarter with a line received late, by priority."

	| late orders |
	late := (((self table: 'lineitem' columns: {
			           (1 -> #integer).
			           (12 -> #string).
			           (13 -> #string) }) select: [ :row | row second < row third ]) collect: [ :row | row first ]) distinct collect: [
		        :each | each -> true ].
	orders := ((self table: 'orders' columns: {
			            (1 -> #integer).
			            (5 -> #string).
			            (6 -> #string) }) select: [ :row | row second >= '1993-07-01' and: [ row second < '1993-10-01' ] ]) collect: [ :row |
		          row first -> row third ].
	^ ((((orders join: late) collect: [ :each | each value first -> 1 ]) reduceByKey: [ :a :b | a + b ]) sorted: [ :a :b |
		   a key <= b key ]) asArray collect: [ :each |
			  {
				  each key.
				  each value } ]
]

{ #category : 'queries' }
DsTpch >> q5 [
	"What the suppliers of each Asian nation sold to customers of the same nation."

	| nations customers orders lines suppliers sales |
	nations := self nationsOf: 'ASIA'.
	customers := ((self table: 'customer' columns: {
			               (1 -> #integer).
			               (4 -> #integer) }) select: [ :row | nations includesKey: row second ]) collect: [ :row |
		             row first -> row second ].
	orders := ((self table: 'orders' columns: {
			            (2 -> #integer).
			            (1 -> #integer).
			            (5 -> #string) }) select: [ :row | row third >= '1994-01-01' and: [ row third < '1995-01-01' ] ]) collect: [ :row |
		          row first -> row second ].
	orders := (orders join: customers) collect: [ :each | each value first -> each value second ].
	lines := (self table: 'lineitem' columns: {
			          (1 -> #integer).
			          (3 -> #integer).
			          (6 -> #hundredths).
			          (7 -> #hundredths) }) collect: [ :row |
			         row first -> {
				         row second.
				         (row third * (100 - row fourth)) } ].
	suppliers := (self table: 'supplier' columns: {
			              (1 -> #integer).
			              (4 -> #integer) }) collect: [ :row | row -> true ].
	sales := (lines join: orders) collect: [ :each |
			         {
				         each value first first.
				         each value second } -> each value first second ].
	sales := (sales join: suppliers) collect: [ :each | (nations at: each key second) -> each value first ].
	sales := (sales reduceByKey: [ :a :b | a + b ]) sorted: [ :a :b | a value >= b value ].
	^ sales asArray collect: [ :each |
			  {
				  each key.
				  (each value / 10000) } ]
]

{ #category : 'queries' }
DsTpch >> q6 [
	"What a year would have brought more without some discounts."

	^ { { ((((self table: 'lineitem' columns: {
			      (5 -> #hundredths).
			      (6 -> #hundredths).
			      (7 -> #hundredths).
			      (11 -> #string) }) select: [ :row |
		     row last >= '1994-01-01' and: [ row last < '1995-01-01' and: [ (row third between: 5 and: 7) and: [ row first < 2400 ] ] ] ])
		    sum: [ :row | row second * row third ]) / 10000) } }
]

{ #category : 'queries' }
DsTpch >> q7 [
	"What France and Germany sold to each other, by year."

	| nations suppliers customers orders lines |
	nations := (self nations select: [ :each | #( 'FRANCE' 'GERMANY' ) includes: each value ]) asDictionary.
	suppliers := ((self table: 'supplier' columns: {
			               (1 -> #integer).
			               (4 -> #integer) }) select: [ :row | nations includesKey: row second ]) collect: [ :row |
		             row first -> (nations at: row second) ].
	customers := ((self table: 'customer' columns: {
			               (1 -> #integer).
			               (4 -> #integer) }) select: [ :row | nations includesKey: row second ]) collect: [ :row |
		             row first -> (nations at: row second) ].
	orders := (((self table: 'orders' columns: {
			             (2 -> #integer).
			             (1 -> #integer) }) collect: [ :row | row first -> row second ]) join: customers) collect: [ :each |
		          each value first -> each value second ].
	lines := (((self table: 'lineitem' columns: {
			            (3 -> #integer).
			            (1 -> #integer).
			            (11 -> #string).
			            (6 -> #hundredths).
			            (7 -> #hundredths) }) select: [ :row | row third >= '1995-01-01' and: [ row third <= '1996-12-31' ] ]) collect: [ :row |
			          row first -> {
				          row second.
				          (row third first: 4) asInteger.
				          (row fourth * (100 - row fifth)) } ]) join: suppliers.
	^ ((((((lines collect: [ :each |
			        | line |
			        line := each value first.
			        line first -> {
				        each value second.
				        line second.
				        line third } ]) join: orders) reject: [ :each | each value first first = each value second ]) collect: [ :each |
			     {
				     each value first first.
				     each value second.
				     each value first second } -> each value first third ]) reduceByKey: [ :a :b | a + b ]) asArray sorted: [ :a :b |
		   a key first < b key first or: [ a key first = b key first and: [ a key third <= b key third ] ] ]) collect: [ :each |
		  each key , { (each value / 10000) } ]
]

{ #category : 'queries' }
DsTpch >> q8 [
	"The share of Brazil in what America bought of a type of part, by year."

	| america sellers parts customers orders lines sales |
	america := self nationsOf: 'AMERICA'.
	sellers := self supplierNations.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (5 -> #string) }) select: [ :row | row second = 'ECONOMY ANODIZED STEEL' ]) collect: [ :row | row first -> true ].
	customers := ((self table: 'customer' columns: {
			               (1 -> #integer).
			               (4 -> #integer) }) select: [ :row | america includesKey: row second ]) collect: [ :row | row first -> true ].
	orders := ((self table: 'orders' columns: {
			            (2 -> #integer).
			            (1 -> #integer).
			            (5 -> #string) }) select: [ :row | row third >= '1995-01-01' and: [ row third <= '1996-12-31' ] ]) collect: [ :row |
			          row first -> {
				          row second.
				          (row third first: 4) asInteger } ].
	orders := (orders join: customers) collect: [ :each | each value first first -> each value first second ].
	lines := (self table: 'lineitem' columns: {
			          (2 -> #integer).
			          (1 -> #integer).
			          (3 -> #integer).
			          (6 -> #hundredths).
			          (7 -> #hundredths) }) collect: [ :row |
			         row first -> {
				         row second.
				         row third.
				         (row fourth * (100 - row fifth)) } ].
	lines := (lines join: parts) collect: [ :each |
			         | line |
			         line := each value first.
			         line first -> {
				         (sellers at: line second).
				         line third } ].
	sales := (lines join: orders) collect: [ :each |
			         | sale |
			         sale := each value first.
			         each value second -> {
				         (sale first = 'BRAZIL'
					          ifTrue: [ sale second ]
					          ifFalse: [ 0 ]).
				         sale second } ].
	sales := (sales reduceByKey: [ :a :b |
			          {
				          (a first + b first).
				          (a second + b second) } ]) sorted: [ :a :b | a key <= b key ].
	^ sales asArray collect: [ :each |
			  {
				  each key.
				  (each value first / each value second) } ]
]

{ #category : 'queries' }
DsTpch >> q9 [
	"The profit on the parts whose name has green in it, by nation and year."

	| sellers parts costs years lines |
	sellers := self supplierNations.
	parts := ((self table: 'part' columns: {
			           (1 -> #integer).
			           (2 -> #string) }) select: [ :row | row second includesSubstring: 'green' ]) collect: [ :row | row first -> true ].
	costs := (self table: 'partsupp' columns: {
			          (1 -> #integer).
			          (2 -> #integer).
			          (4 -> #hundredths) }) collect: [ :row |
			         {
				         row first.
				         row second } -> row third ].
	years := (self table: 'orders' columns: {
			          (1 -> #integer).
			          (5 -> #string) }) collect: [ :row | row first -> (row second first: 4) asInteger ].
	lines := (((self table: 'lineitem' columns: {
			            (2 -> #integer).
			            (3 -> #integer).
			            (1 -> #integer).
			            (5 -> #hundredths).
			            (6 -> #hundredths).
			            (7 -> #hundredths) }) collect: [ :row | row first -> row ]) join: parts) collect: [ :each |
			         | row |
			         row := each value first.
			         (row first: 2) -> {
				         row third.
				         row fourth.
				         (row fifth * (100 - row last)) } ].
	^ ((((((lines join: costs) collect: [ :each |
			       | line |
			       line := each value first.
			       line first -> {
				       (sellers at: each key second).
				       (line third - (each value second * line second)) } ]) join: years) collect: [ :each |
			     {
				     each value first first.
				     each value second } -> each value first second ]) reduceByKey: [ :a :b | a + b ]) sorted: [ :a :b |
		   a key first < b key first or: [ a key first = b key first and: [ a key second >= b key second ] ] ]) asArray collect: [ :each |
		  each key , { (each value / 10000) } ]
]

{ #category : 'comparing' }
DsTpch >> report [
	"Answer a text with a line for each query."

	^ String streamContents: [ :stream |
			  1 to: 22 do: [ :each |
					  | difference time |
					  time := [ difference := self check: each ] timeToRun.
					  stream
						  nextPutAll: 'Q';
						  print: each;
						  nextPutAll: ': ';
						  nextPutAll: (difference ifNil: [ 'the same' ]);
						  nextPutAll: ', ';
						  print: time asMilliSeconds;
						  nextPutAll: ' ms';
						  cr ] ]
]

{ #category : 'tables' }
DsTpch >> setDirectory: aFileReference pool: aPool [

	directory := aFileReference.
	pool := aPool
]

{ #category : 'tables' }
DsTpch >> supplierNations [
	"Answer the name of the nation of each supplier, by key."

	| names |
	names := self nations asDictionary.
	^ ((self table: 'supplier' columns: {
			    (1 -> #integer).
			    (4 -> #integer) }) collect: [ :row | row first -> (names at: row second) ]) asDictionary
]

{ #category : 'tables' }
DsTpch >> table: aString columns: associations [
	"Answer the rows of a table with these columns only. The type #hundredths is an exact integer."

	| format hundredths |
	hundredths := [ :text | (text copyWithout: $.) asInteger ].
	format := DsCsvFormat new separator: $|.
	associations do: [ :each |
			format column: each key as: (each value = #hundredths
					 ifTrue: [ hundredths ]
					 ifFalse: [ each value ]) ].
	^ pool csv: directory / (aString , '.csv') format: format
]
