"
I test that the copy of a block keeps the values that the variables around the block had when it was made. I need no worker.
"
Class {
	#name : 'DsBlockSnapshotTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'helpers' }
DsBlockSnapshotTest >> assertUndeclared: aString answers: anInteger [
	"The string is code that ends with a block. It gets 10, after `factor` was assigned again."

	| playground copy |
	playground := DsTestPlayground new.
	playground evaluate: 'factor := 2'.
	copy := (playground evaluate: aString) distributedFunction.
	playground evaluate: 'factor := 100'.
	self assert: (copy value: 10) equals: anInteger.
	self assert: ((self sentAndBack: copy) value: 10) equals: anInteger
]

{ #category : 'helpers' }
DsBlockSnapshotTest >> sentAndBack: anObject [

	^ DsSerializer objectFrom: (DsSerializer bytesOf: anObject)
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testAssignedVariable [

	| factor copy |
	factor := 2.
	copy := [ :each | each * factor ] distributedFunction.
	factor := 100.
	self assert: (copy value: 10) equals: 20.
	self assert: ((self sentAndBack: copy) value: 10) equals: 20
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testAssignedVariableOfAnInnerBlock [

	| factor copy |
	factor := 2.
	copy := [ :each | (1 to: 3) inject: 0 into: [ :sum :number | sum + (number * each * factor) ] ] distributedFunction.
	factor := 100.
	self assert: (copy value: 10) equals: 120.
	self assert: ((self sentAndBack: copy) value: 10) equals: 120
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testBlockInAVariable [

	| factor double copy |
	factor := 2.
	double := [ :each | each * factor ].
	copy := [ :each | (double value: each) + 1 ] distributedFunction.
	factor := 100.
	double := nil.
	self assert: (copy value: 10) equals: 21.
	self assert: ((self sentAndBack: copy) value: 10) equals: 21
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testBlockThatCallsItself [

	| factorial copy |
	factorial := nil.
	factorial := [ :number |
		             number < 2
			             ifTrue: [ 1 ]
			             ifFalse: [ number * (factorial value: number - 1) ] ].
	copy := factorial distributedFunction.
	factorial := nil.
	self assert: (copy value: 5) equals: 120.
	self assert: ((self sentAndBack: copy) value: 5) equals: 120
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testCopyThatIsSentTwice [
	"A block that came from another image goes on to a third one."

	| factor copy |
	factor := 2.
	copy := [ :each | each * factor ].
	factor := 3.
	copy := self sentAndBack: (self sentAndBack: copy).
	self assert: (copy value: 10) equals: 30.
	self assert: copy distributedLabel equals: '[ :each | each * factor ]'
]

{ #category : 'tests - playground' }
DsBlockSnapshotTest >> testEqualBlocksOfAPlayground [
	"The same source in the same class, with the same values."

	| playground cut |
	playground := DsTestPlayground new.
	cut := [ :width :source |
		       (playground bindingOf: 'width') value: width.
		       DsBlockCut partitions: 4 block: (playground evaluate: source) ].
	self assert: (cut value: 10 value: '[ :key | key // width ]') equals: (cut value: 10 value: '[ :key | key // width ]').
	self assert: (cut value: 10 value: '[ :key | key // width ]') hash equals: (cut value: 10 value: '[ :key | key // width ]') hash.
	self deny: (cut value: 10 value: '[ :key | key // width ]') equals: (cut value: 1 value: '[ :key | key // width ]').
	self deny: (cut value: 10 value: '[ :key | key // width ]') equals: (cut value: 10 value: '[ :key | key + width ]')
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testFileInAVariable [
	"A file reference answers #isBlock for the file, and fails when there is none."

	| file copy other |
	file := FileLocator temp asFileReference / UUID new asString.
	copy := [ :each | file / each ].
	other := copy distributedFunction.
	self assert: (other value: 'a') equals: file / 'a'.
	self assert: ((self sentAndBack: copy) value: 'a') equals: file / 'a'.
	self assert: (DsBlockCut partitions: 2 block: copy) equals: (DsBlockCut partitions: 2 block: copy)
]

{ #category : 'tests - playground' }
DsBlockSnapshotTest >> testInnerBlocksOfAPlaygroundAreNotEqual [
	"They are in the same method."

	| block |
	block := (DsTestPlayground new evaluate:
		          'one := 1. [ :first | first ifTrue: [ [ :key | key + one ] ] ifFalse: [ [ :key | key - one ] ] ]') distributedFunction.
	self deny: (DsBlockCut partitions: 4 block: (block value: true)) equals: (DsBlockCut partitions: 4 block: (block value: false)).
	self assert: (DsBlockCut partitions: 4 block: (block value: true)) equals: (DsBlockCut partitions: 4 block: (block value: true))
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testOtherVariablesStay [
	"The method shares both variables with blocks. A lock cannot be sent, and nobody needs it."

	| factor lock copy readLock |
	factor := nil.
	lock := nil.
	copy := [ :each | each * factor ].
	readLock := [ lock ].
	factor := 2.
	lock := Mutex new.
	self assert: ((self sentAndBack: copy) value: 10) equals: 20.
	self should: [ self sentAndBack: readLock ] raise: DsNotSendable
]

{ #category : 'tests - playground' }
DsBlockSnapshotTest >> testPoolInAnUndeclaredVariable [
	"The method of the block holds the pool, and the block does not need it."

	| copy |
	copy := DsTestPlayground new evaluate: 'pool := DsPool new. lock := Mutex new. factor := 2. [ :each | each * factor ]'.
	self assert: ((self sentAndBack: copy) value: 10) equals: 20.
	self assert: ((self sentAndBack: copy distributedFunction) value: 10) equals: 20.
	copy := DsTestPlayground new evaluate: 'pool := DsPool new. [ :each | pool ]'.
	self should: [ self sentAndBack: copy ] raise: DsNotSendable
]

{ #category : 'tests - playground' }
DsBlockSnapshotTest >> testPresenterOfAPlayground [
	"The compiler of the real one knows the presenter, and with it the whole user interface."

	| block |
	block := SpCodePresenter new
		         beForScripting;
		         evaluate: 'pool := DsPool new. factor := 2. [ :each | each * factor ]'
		         onCompileError: [ self fail ]
		         onError: [ :error | error signal ].
	self assert: ((self sentAndBack: block) value: 10) equals: 20
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testSendingTakesTheValueOfThatMoment [
	"What a task does, which is sent once."

	| factor block |
	factor := 2.
	block := [ :each | each * factor ].
	factor := 3.
	self assert: ((self sentAndBack: block) value: 10) equals: 30
]

{ #category : 'tests - sort functions' }
DsBlockSnapshotTest >> testSortFunction [
	"The one from outside goes on as it is."

	| sign functions copies |
	sign := 1.
	functions := {
		             [ :each | each * sign ] ascending.
		             [ :each | each * sign ] descending.
		             [ :a :b | a - b * sign ] ascending.
		             (#isString ascending , [ :each | each * sign ] ascending).
		             [ :each | each * sign ] ascending undefinedFirst }.
	copies := functions collect: [ :each | each distributedFunction ].
	sign := -1.
	self assert: (functions collect: [ :each | each value: 1 value: 2 ]) equals: #( false true false false false ).
	self assert: (copies collect: [ :each | each value: 1 value: 2 ]) equals: #( true false true true true ).
	self assert: ((self sentAndBack: copies) collect: [ :each | each value: 1 value: 2 ]) equals: #( true false true true true )
]

{ #category : 'tests - sort functions' }
DsBlockSnapshotTest >> testSortFunctionInAVariable [

	| sign order block cut |
	sign := 1.
	order := [ :each | each * sign ] ascending.
	block := [ :key |
		         (order value: key value: 5)
			         ifTrue: [ 0 ]
			         ifFalse: [ 1 ] ].
	cut := DsBlockCut partitions: 2 block: block.
	self assert: cut equals: (DsBlockCut partitions: 2 block: block).
	sign := -1.
	self assert: (cut function value: 1) equals: 0.
	self deny: cut equals: (DsBlockCut partitions: 2 block: block)
]

{ #category : 'tests - sort functions' }
DsBlockSnapshotTest >> testSortFunctionThatCannotBeSent [

	self should: [ [ :each | each = self ] ascending distributedFunction ] raise: DsNotSendable
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testUndeclaredVariable [

	self assertUndeclared: '[ :each | each * factor ]' answers: 20.
	self assertUndeclared: '[ :each | (1 to: 3) inject: 0 into: [ :sum :number | sum + (number * each * factor) ] ]' answers: 120.
	self assertUndeclared: 'double := [ :each | each * factor ]. [ :each | (double value: each) + 1 ]' answers: 21.
	self assertUndeclared: '| double | double := [ :each | each * factor ]. [ :each | (double value: each) + 1 ]' answers: 21
]

{ #category : 'tests' }
DsBlockSnapshotTest >> testUndeclaredVariableAndABlockThatNeedsNothing [

	self assertUndeclared: '[ :each | each * factor + ([ :any | any * 3 ] value: 1) ]' answers: 23
]

{ #category : 'tests - playground' }
DsBlockSnapshotTest >> testVariablesOfAPlaygroundOfEachKind [
	"Declared or not, assigned by another block or not, and one that has the name of a variable inside."

	| copy expected |
	copy := (DsTestPlayground new evaluate: '| a b c |
	a := 1. b := 10. c := 0. [ c := 100 ] value. d := 1000.
	[ :each | | sum | sum := each. #( 1 2 ) do: [ :number | sum := sum + (a + b + c + d * number) ].
		sum + (#( 1 ) inject: 0 into: [ :d1 :a1 | d1 + a1 + ([ :d | d ] value: b) ]) ]') distributedFunction.
	expected := 5 + (1111 * 3) + 11.
	self assert: (copy value: 5) equals: expected.
	self assert: ((self sentAndBack: copy) value: 5) equals: expected
]
