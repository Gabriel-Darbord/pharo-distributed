"
I compare a pool of 1, 2 and 4 workers with a plain loop in one image that does the same work without the library. Two cases are made for a pool: one that computes much, and one that exchanges much. The two others are not: a pool is slower there, and the report shows it.

	DsSpeed new report

I answer a table in Markdown. Each time is the median of five runs, after one that does not count. Each run must answer what the plain loop answered. `DsSpeed new scale: 1/10` makes the cases smaller, for a quick look.
"
Class {
	#name : 'DsSpeed',
	#superclass : 'Object',
	#instVars : [
		'runs',
		'scale',
		'cases'
	],
	#category : 'Distributed-Benchmarks',
	#package : 'Distributed-Benchmarks'
}

{ #category : 'private' }
DsSpeed >> add: aString plain: aBlock pool: anotherBlock [

	cases add: {
			aString.
			aBlock.
			anotherBlock }
]

{ #category : 'cases' }
DsSpeed >> addLargeAnswer [
	"The work for each element is less than what it costs to send its result."

	| count |
	count := self scaled: 1000000.
	self
		add: 'Large answer: add 1 to ' , count printString , ' numbers, and bring all of them back'
		plain: [ (1 to: count) collect: [ :each | each + 1 ] ]
		pool: [ :pool | ((pool partition: (1 to: count)) collect: [ :each | each + 1 ]) asArray ]
]

{ #category : 'cases' }
DsSpeed >> addPrimes [
	"Much computing, and one number that comes back."

	| count isPrime |
	count := self scaled: 6000000.
	isPrime := [ :number |
		           | divisor |
		           divisor := 3.
		           [ divisor * divisor <= number and: [ number \\ divisor ~= 0 ] ] whileTrue: [ divisor := divisor + 2 ].
		           divisor * divisor > number ].
	self
		add: 'Compute: count the odd primes below ' , (count * 2) printString
		plain: [ (1 to: count) count: [ :each | isPrime value: each * 2 + 1 ] ]
		pool: [ :pool | (pool partition: (1 to: count)) count: [ :each | isPrime value: each * 2 + 1 ] ]
]

{ #category : 'cases' }
DsSpeed >> addSmallWork [

	self
		add: 'Small work: sum the squares of 10000 numbers'
		plain: [ (1 to: 10000) inject: 0 into: [ :sum :each | each * each + sum ] ]
		pool: [ :pool | (pool partition: (1 to: 10000)) sum: [ :each | each * each ] ]
]

{ #category : 'cases' }
DsSpeed >> addSumByKey [
	"Nearly each record goes from one worker to another."

	| count keyOf |
	count := self scaled: 4000000.
	keyOf := [ :number | (number * 1103515245 + 12345 bitAnd: 16r7FFFFFFF) \\ (count // 4) ].
	self
		add: 'Exchange: sum ' , count printString , ' numbers by ' , (count // 4) printString , ' keys, and keep the largest sum'
		plain: [
				| sums |
				sums := Dictionary new.
				1 to: count do: [ :each |
						| key |
						key := keyOf value: each.
						sums at: key put: (sums at: key ifAbsent: [ 0 ]) + each ].
				sums values max ]
		pool: [ :pool |
			(((pool partition: (1 to: count)) collect: [ :each | (keyOf value: each) -> each ]) reduceByKey: [ :a :b | a + b ]) values max ]
]

{ #category : 'initialization' }
DsSpeed >> initialize [

	super initialize.
	runs := 5.
	scale := 1.
	cases := OrderedCollection new
]

{ #category : 'private' }
DsSpeed >> millisecondsFor: aBlock answering: anObject [

	| times |
	self run: aBlock answering: anObject.
	times := (1 to: runs) collect: [ :each | self run: aBlock answering: anObject ].
	^ times median
]

{ #category : 'private' }
DsSpeed >> print: milliseconds [

	^ milliseconds printShowingDecimalPlaces: (milliseconds < 10
			   ifTrue: [ 1 ]
			   ifFalse: [ 0 ])
]

{ #category : 'reporting' }
DsSpeed >> report [

	| expected results |
	cases removeAll.
	self
		addPrimes;
		addSumByKey;
		addLargeAnswer;
		addSmallWork.
	expected := cases collect: [ :each | each second value ].
	results := cases
		           with: expected
		           collect: [ :each :value | OrderedCollection with: (self millisecondsFor: each second answering: value) ].
	#( 1 2 4 ) do: [ :count | self reportPoolOf: count expected: expected on: results ].
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: '| Work | plain loop, ms | 1 worker | 2 workers | 4 workers |';
				  lf;
				  nextPutAll: '| --- | ---: | ---: | ---: | ---: |';
				  lf.
			  cases with: results do: [ :each :times | self write: times of: each first on: stream ] ]
]

{ #category : 'reporting' }
DsSpeed >> reportPoolOf: count expected: expected on: results [

	| pool |
	pool := DsPool new
		        workerCount: count;
		        start;
		        yourself.
	[
		cases doWithIndex: [ :each :index |
			(results at: index) add: (self millisecondsFor: [ each third value: pool ] answering: (expected at: index)) ] ] ensure: [
		pool stop ]
]

{ #category : 'private' }
DsSpeed >> run: aBlock answering: anObject [

	| start value milliseconds |
	Smalltalk garbageCollect.
	start := Time microsecondClockValue.
	value := aBlock value.
	milliseconds := Time microsecondClockValue - start / 1000.0.
	value = anObject ifFalse: [ self error: 'A run answered something else than the plain loop' ].
	^ milliseconds
]

{ #category : 'accessing' }
DsSpeed >> runs: anInteger [

	runs := anInteger
]

{ #category : 'accessing' }
DsSpeed >> scale: aNumber [

	scale := aNumber
]

{ #category : 'private' }
DsSpeed >> scaled: anInteger [

	^ (anInteger * scale) asInteger
]

{ #category : 'reporting' }
DsSpeed >> write: times of: aString on: aStream [
	"After the milliseconds comes how many times faster than the plain loop that is."

	aStream
		nextPutAll: '| ';
		nextPutAll: aString;
		nextPutAll: ' | ';
		nextPutAll: (self print: times first).
	times allButFirstDo: [ :each |
			aStream
				nextPutAll: ' | ';
				nextPutAll: (self print: each);
				nextPutAll: ' (';
				nextPutAll: (times first / each printShowingDecimalPlaces: 2);
				nextPutAll: ' times)' ].
	aStream
		nextPutAll: ' |';
		lf
]
