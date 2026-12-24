"
I copy a block, with the values that the variables around it have now. A block does not hold the values of the variables that its method assigns: it shares these variables with the method. My copy shares nothing, so it does the same for ever, whatever the method assigns later.

	factor := 1.
	copy := DsBlockSnapshot new copyOf: [ :each | each * factor ].
	factor := 2.
	copy value: 10.	""10""

I refuse a block that means something else in another image, as DsBlockCheck does.

The compiler puts the variables that a block shares with its method in an array, and the block holds the array. I make a new array, with only the variables that the block reads: the others may hold much that nobody needs, or something that cannot be sent.

The method of a Playground is in no class, so it would have to travel with its block. And it holds each variable that nobody declared, for example the pool. So I compile the source of such a block again, alone in a method, with the variables from outside as temporary variables that the copy holds.

A block that is in a variable is copied in the same way, and so are the blocks of a sort function. Any other object is not copied: when it changes, my copy sees it.

I also say whether two copies do the same.

"
Class {
	#name : 'DsBlockSnapshot',
	#superclass : 'Object',
	#instVars : [
		'copies',
		'compared'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'private - playground' }
DsBlockSnapshot >> copyAloneOf: aBlock [
	"The variables from outside are never assigned in the new method, so the block holds each of them by itself."

	| values method copy |
	values := self valuesAround: aBlock.
	method := aBlock compiledBlock method methodClass compiler
		          source: (String streamContents: [ :stream |
						           stream
							           nextPutAll: self selectorOfAlone;
							           nextPutAll: ' | '.
						           values keys sorted do: [ :each |
								           stream
									           nextPutAll: each;
									           space ].
						           stream
							           nextPutAll: '| ^ ';
							           nextPutAll: (DsBlockCheck sourceNodeOf: aBlock) sourceCode ]);
		          compile.
	copy := self looseCopyOf: (method valueWithReceiver: nil arguments: #(  )).
	self know: copy of: aBlock.
	self variablesHeldBy: copy do: [ :each :position | copy at: position put: (self valueOf: (values at: each name asSymbol)) ].
	^ copy
]

{ #category : 'copying' }
DsBlockSnapshot >> copyOf: aBlock [
	"Signal DsNotSendable when a worker could not run it. A block may call itself, through a variable that holds it. So its copy is known before its variables are copied, and a copy is its own copy."

	| method |
	copies at: aBlock ifPresent: [ :known | ^ known ].
	(DsBlockCheck on: aBlock) check.
	method := aBlock compiledBlock method.
	(method isInstalled or: [ self isAlone: method ]) ifFalse: [ ^ self copyAloneOf: aBlock ].
	(aBlock numCopiedValues = 0 and: [ aBlock outerContext isNil ]) ifTrue: [ ^ aBlock ].
	^ self copyVariablesOf: aBlock to: (self looseCopyOf: aBlock)
]

{ #category : 'private' }
DsBlockSnapshot >> copyVariablesOf: aBlock to: aCopy [

	| shared |
	self know: aCopy of: aBlock.
	aBlock numCopiedValues = 0 ifTrue: [ ^ aCopy ].
	shared := self sharedVariablesOf: aBlock.
	1 to: aBlock numCopiedValues do: [ :position |
			| value |
			value := aBlock at: position.
			aCopy at: position put: (shared
					 at: position
					 ifPresent: [ :variables |
							 | values |
							 values := Array new: value size.
							 variables do: [ :variable | values at: variable index put: (self valueOf: (value at: variable index)) ].
							 values ]
					 ifAbsent: [ self valueOf: value ]) ].
	^ aCopy
]

{ #category : 'comparing' }
DsBlockSnapshot >> does: aBlock theSameAs: anotherBlock [
	"Whether two copies surely do the same: they have the same code, and their variables hold the same objects, or blocks that do the same."

	| shared |
	(aBlock == anotherBlock or: [ (compared at: aBlock ifAbsent: [ nil ]) == anotherBlock ]) ifTrue: [ ^ true ].
	(self isCodeOf: aBlock theSameAs: anotherBlock) ifFalse: [ ^ false ].
	aBlock numCopiedValues = 0 ifTrue: [ ^ true ].
	compared at: aBlock put: anotherBlock.
	shared := self sharedVariablesOf: aBlock.
	^ (1 to: aBlock numCopiedValues) allSatisfy: [ :position |
			  | value other |
			  value := aBlock at: position.
			  other := anotherBlock at: position.
			  shared
				  at: position
				  ifPresent: [ :variables |
				  variables allSatisfy: [ :variable | self is: (value at: variable index) theSameAs: (other at: variable index) ] ]
				  ifAbsent: [ self is: value theSameAs: other ] ]
]

{ #category : 'comparing' }
DsBlockSnapshot >> hashOf: aBlock [
	"The same for blocks that do the same."

	| code |
	code := aBlock compiledBlock.
	^ (self isAllOfItsMethod: code)
		  ifTrue: [ code method sourceCode hash ]
		  ifFalse: [ code identityHash ]
]

{ #category : 'private' }
DsBlockSnapshot >> holdsBlock: aValue [
	"Not with #isBlock: a file reference understands it as a question about the file, and fails when there is none."

	^ aValue isKindOf: BlockClosure
]

{ #category : 'initialization' }
DsBlockSnapshot >> initialize [

	super initialize.
	copies := IdentityDictionary new.
	compared := IdentityDictionary new
]

{ #category : 'comparing' }
DsBlockSnapshot >> is: aValue theSameAs: anotherValue [

	| parts others |
	aValue == anotherValue ifTrue: [ ^ true ].
	aValue class == anotherValue class ifFalse: [ ^ false ].
	(self holdsBlock: aValue) ifTrue: [ ^ self does: aValue theSameAs: anotherValue ].
	(aValue isKindOf: SortFunction) ifFalse: [ ^ false ].
	parts := aValue distributedParts.
	others := anotherValue distributedParts.
	^ (1 to: parts size) allSatisfy: [ :index | self is: (parts at: index) theSameAs: (others at: index) ]
]

{ #category : 'comparing' }
DsBlockSnapshot >> isAllOfItsMethod: aCompiledBlock [
	"Not for a block inside of the block of a Playground."

	^ aCompiledBlock outerCode == aCompiledBlock method and: [ self isAlone: aCompiledBlock method ]
]

{ #category : 'private - playground' }
DsBlockSnapshot >> isAlone: aMethod [

	^ aMethod selector = self selectorOfAlone
]

{ #category : 'comparing' }
DsBlockSnapshot >> isCodeOf: aBlock theSameAs: anotherBlock [
	"From the same place in the code. Two blocks of a Playground have a method each: there the same source counts, which reads the same variables."

	| code other |
	code := aBlock compiledBlock.
	other := anotherBlock compiledBlock.
	code == other ifTrue: [ ^ true ].
	^ (self isAllOfItsMethod: code) and: [
			  (self isAllOfItsMethod: other) and: [
				  code method methodClass == other method methodClass and: [ code method sourceCode = other method sourceCode ] ] ]
]

{ #category : 'private - playground' }
DsBlockSnapshot >> isMade: aVariable [
	"Whether a tool made it, such as a Playground or a debugger, and no class or environment knows it."

	^ ((aVariable isKindOf: LocalVariable) or: [
			   aVariable isGlobalVariable or: [
				   aVariable isClassVariable or: [ aVariable isUndeclaredVariable or: [ aVariable isPseudoVariable ] ] ] ]) not
]

{ #category : 'private' }
DsBlockSnapshot >> know: aCopy of: aBlock [

	copies
		at: aBlock put: aCopy;
		at: aCopy put: aCopy
]

{ #category : 'private' }
DsBlockSnapshot >> looseCopyOf: aBlock [
	"Without what ties it to the method that made it. A block that needs nothing from outside has none of that."

	^ aBlock outerContext ifNil: [ aBlock copy ] ifNotNil: [
			  aBlock copy
				  outerContext: nil;
				  receiver: nil;
				  yourself ]
]

{ #category : 'private - playground' }
DsBlockSnapshot >> selectorOfAlone [
	"Of the method that has nothing but a block of a Playground."

	^ #blockOfAPlayground
]

{ #category : 'private' }
DsBlockSnapshot >> sharedVariablesOf: aBlock [
	"The block holds values, one after the other, and arrays of the variables that it shares. Answer the positions of these arrays, each with the variables in it that the block reads."

	| positions shared |
	positions := Dictionary new.
	self variablesHeldBy: aBlock do: [ :each :position | each isStoringTempVector ifTrue: [ positions at: each name put: position ] ].
	shared := Dictionary new.
	positions do: [ :position | shared at: position put: Set new ].
	positions ifNotEmpty: [
			(DsBlockCheck sourceNodeOf: aBlock) variableNodes do: [ :each |
					| variable |
					variable := each variable.
					((variable isKindOf: LocalVariable) and: [ variable isTempVectorTemp ]) ifTrue: [
						positions at: variable vectorName ifPresent: [ :position | (shared at: position) add: variable ] ] ] ].
	^ shared
]

{ #category : 'private' }
DsBlockSnapshot >> valueOf: aValue [

	(self holdsBlock: aValue) ifTrue: [ ^ self copyOf: aValue ].
	(aValue isKindOf: SortFunction) ifTrue: [ ^ aValue distributedCopy: [ :each | self valueOf: each ] ].
	^ aValue
]

{ #category : 'private - playground' }
DsBlockSnapshot >> valuesAround: aBlock [
	"Answer the values of the variables from outside that the block reads, by name: those that the method declares, and those that the Playground made, which the code itself knows."

	| values shared |
	values := Dictionary new.
	shared := self sharedVariablesOf: aBlock.
	self variablesHeldBy: aBlock do: [ :each :position |
			| held |
			held := aBlock at: position.
			shared
				at: position
				ifPresent: [ :variables | variables do: [ :variable | values at: variable name asSymbol put: (held at: variable index) ] ]
				ifAbsent: [ values at: each name asSymbol put: held ] ].
	(DsBlockCheck sourceNodeOf: aBlock) variableNodes do: [ :each |
		(self isMade: each variable) ifTrue: [ values at: each name asSymbol put: each variable read ] ].
	^ values
]

{ #category : 'private' }
DsBlockSnapshot >> variablesHeldBy: aBlock do: aTwoArgumentBlock [
	"The variables from outside that the block holds, each with its position in the block. The compiler lists some of the block's own there too."

	| scope |
	scope := (DsBlockCheck sourceNodeOf: aBlock) scope.
	scope copiedVars do: [ :each |
		each originalVar scope == scope ifFalse: [ aTwoArgumentBlock value: each value: each index - aBlock numArgs ] ]
]
