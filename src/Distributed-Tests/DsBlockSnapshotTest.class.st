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

{ #category : 'tests' }
DsBlockSnapshotTest >> testSendingTakesTheValueOfThatMoment [
	"What a task does, which is sent once."

	| factor block |
	factor := 2.
	block := [ :each | each * factor ].
	factor := 3.
	self assert: ((self sentAndBack: block) value: 10) equals: 30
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
